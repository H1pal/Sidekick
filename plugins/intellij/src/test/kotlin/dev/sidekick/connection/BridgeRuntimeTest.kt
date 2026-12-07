package dev.sidekick.connection

import dev.sidekick.contract.*
import dev.sidekick.core.*
import dev.sidekick.transport.*
import kotlinx.coroutines.*
import org.junit.Assert.*
import org.junit.Test
import java.awt.EventQueue
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.attribute.PosixFilePermissions
import java.util.UUID
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.concurrent.thread

class BridgeRuntimeTest {
    private val serverId="90000000-0000-4000-8000-000000000001"
    private val sessionId="60000000-0000-4000-8000-000000000001"
    private val project=UUID.randomUUID()
    private fun run(state:RunState=RunState.RUNNING,id:UUID=UUID.randomUUID())=RunObservation(RunKey(project,UUID.randomUUID(),id),
        "JUnit", "2026-10-24T01:02:03Z",if(state==RunState.RUNNING)null else "2026-10-24T01:02:04Z",state,null,null)

    @Test fun `opt in uses fake credentials and actual TCP health register snapshot events then empty membership`() = runBlocking<Unit> {
        val synchronized=CompletableDeferred<Unit>();val finished=CompletableDeferred<Unit>();val removed=CompletableDeferred<Unit>()
        Tcp { request,socket ->
            val path=request.substringBefore('\n').trim()
            when {
                path.startsWith("GET /v1/health ") -> socket.reply(200,fixture("health"))
                path.startsWith("POST /v1/sessions ") -> {
                    assertEquals("junit_status",com.google.gson.JsonParser.parseString(request.substringAfter("\r\n\r\n")).asJsonObject["capabilities"].asJsonArray.single().asString)
                    socket.reply(201,fixture("session-register-response"))
                }
                path.startsWith("PUT /v1/sessions/$sessionId/snapshot ") -> {
                    val snapshot=RunWireCodec.decodeSnapshot(request.substringAfter("\r\n\r\n"))
                    socket.reply(200,RunWireCodec.encode(WireSnapshotReceipt(snapshot.runs.map{it.runId},emptyList())))
                    if(snapshot.projects.isEmpty())removed.complete(Unit) else synchronized.complete(Unit)
                }
                path.startsWith("POST /v1/sessions/$sessionId/events ") -> {
                    val batch=RunWireCodec.decodeEventBatch(request.substringAfter("\r\n\r\n"))
                    assertEquals(WireRunStatus.UNKNOWN,(batch.events.single().data as WireFinishedData).status)
                    socket.reply(200,RunWireCodec.encode(WireEventReceipt(batch.events.map{it.eventId},emptyList(),emptyList())))
                    finished.complete(Unit)
                }
                else -> error("Unexpected fixed endpoint")
            }
        }.use { tcp -> directory(tcp.port) { path ->
            val owner=CoroutineScope(SupervisorJob()+Dispatchers.Default);val backend=Credentials();val handle=UUID.randomUUID()
            backend.values[handle]="a".repeat(64)
            val runtime=BridgeConnectionRuntime(owner,handle,path,BridgeTokenStore(backend),"0.1-test","262")
            try {
                val start=run();runtime.observe(start);delay(100);assertTrue(tcp.requests.isEmpty());assertEquals(0,backend.loads)
                runtime.setProject(project,"sample",true,listOf(start));withTimeout(5000){synchronized.await()}
                runtime.observe(start.copy(state=RunState.UNKNOWN,finishedAt="2026-10-24T01:02:04Z"));withTimeout(5000){finished.await()}
                runtime.setProject(project,"sample",false);withTimeout(5000){removed.await()}
                assertFalse(backend.onEdt);assertTrue(tcp.requests.all{it.contains("Authorization: Bearer ${"a".repeat(64)}",true)})
            } finally {runtime.close();assertTrue(owner.isActive);owner.cancel()}
        } }
    }
    @Test fun `runtime disposal cancels stalled actual response and preserves injected owner`() = runBlocking<Unit> {
        val entered=CompletableDeferred<Unit>();val eof=CompletableDeferred<Int>()
        Tcp { request,socket ->
            when {
                request.startsWith("GET ") -> socket.reply(200,fixture("health"))
                request.startsWith("POST /v1/sessions ") -> socket.reply(201,fixture("session-register-response"))
                else -> {entered.complete(Unit);socket.soTimeout=3000;eof.complete(socket.getInputStream().read())}
            }
        }.use { tcp -> directory(tcp.port) { path ->
            val owner=CoroutineScope(SupervisorJob()+Dispatchers.Default);val backend=Credentials();val handle=UUID.randomUUID();backend.values[handle]="a".repeat(64)
            val runtime=BridgeConnectionRuntime(owner,handle,path,BridgeTokenStore(backend),"0.1","262")
            try {runtime.setProject(project,"sample",true);withTimeout(5000){entered.await()};runtime.close()
                assertEquals(-1,withTimeout(5000){eof.await()});assertTrue(owner.isActive)
            } finally {runtime.close();owner.cancel()}
        } }
    }
    @Test fun `auth stops actual network until masked token replacement updates only credential backend`() = runBlocking<Unit> {
        val first=CompletableDeferred<Unit>();val second=CompletableDeferred<Unit>()
        Tcp { request,socket ->
            if(request.contains("Bearer ${"a".repeat(64)}")){socket.reply(401,"""{"error":{"code":"UNAUTHORIZED"}}""");first.complete(Unit)}
            else {assertTrue(request.contains("Bearer ${"b".repeat(64)}"));socket.reply(401,"""{"error":{"code":"UNAUTHORIZED"}}""");second.complete(Unit)}
        }.use { tcp -> directory(tcp.port) { path ->
            val owner=CoroutineScope(SupervisorJob()+Dispatchers.Default);val backend=Credentials();val handle=UUID.randomUUID();backend.values[handle]="a".repeat(64)
            val runtime=BridgeConnectionRuntime(owner,handle,path,BridgeTokenStore(backend),"0.1","262")
            try {
                runtime.setProject(project,"sample",true);withTimeout(5000){first.await()}
                // The fake server writing 401 is earlier than the runtime processing it.
                withTimeout(5000) {
                    while (runtime.status() != ConnectionStatus.AUTHENTICATION_REQUIRED) delay(5)
                }
                delay(100)
                assertEquals(ConnectionStatus.AUTHENTICATION_REQUIRED,runtime.status());assertEquals(1,tcp.requests.size)
                runtime.replaceToken(BridgeToken.parse("b".repeat(64))).join();withTimeout(5000){second.await()}
                assertEquals("b".repeat(64),backend.values[handle]);runtime.deleteToken().join();assertFalse(backend.values.containsKey(handle))
            } finally {runtime.close();owner.cancel()}
        } }
    }
    private class Credentials:BridgeCredentialBackend {
        val values=java.util.concurrent.ConcurrentHashMap<UUID,String>();var onEdt=false;var loads=0
        override fun load(handle:UUID):String? {onEdt=onEdt||EventQueue.isDispatchThread();loads++;return values[handle]}
        override fun store(handle:UUID,secret:String?) {onEdt=onEdt||EventQueue.isDispatchThread();if(secret==null)values.remove(handle)else values[handle]=secret}
    }
    private suspend fun directory(port:Int,body:suspend(Path)->Unit) {
        val path=Files.createTempDirectory("sidekick-runtime-").toRealPath();Files.setPosixFilePermissions(path,PosixFilePermissions.fromString("rwx------"))
        val file=path.resolve("bridge.json");Files.writeString(file,"""{"port":$port,"server_instance_id":"$serverId","protocol_version":1}""")
        Files.setPosixFilePermissions(file,PosixFilePermissions.fromString("rw-------"))
        try {body(file)} finally {Files.deleteIfExists(file);Files.deleteIfExists(path)}
    }
    private fun fixture(name:String)=checkNotNull(javaClass.getResourceAsStream("/$name.json")).bufferedReader(Charsets.UTF_8).use{it.readText()}
    private class Tcp(private val answer:(String,Socket)->Unit):AutoCloseable {
        private val server=ServerSocket(0,20,InetAddress.getByName("127.0.0.1"));val port=server.localPort
        val requests=CopyOnWriteArrayList<String>();private val sockets=CopyOnWriteArrayList<Socket>();@Volatile var failure:Throwable?=null
        private val worker=thread(isDaemon=true,name="sidekick-test-loopback") {
            try {while(!server.isClosed){server.accept().use{socket->sockets+=socket;socket.soTimeout=5000
                val input=socket.getInputStream();val header=StringBuilder()
                while(!header.endsWith("\r\n\r\n")){val b=input.read();check(b>=0&&header.length<8192);header.append(b.toChar())}
                val length=header.lines().firstOrNull{it.startsWith("Content-Length:",true)}?.substringAfter(':')?.trim()?.toInt()?:0
                val payload=input.readNBytes(length);check(payload.size==length)
                val request=header.toString()+payload.toString(Charsets.UTF_8);requests+=request;answer(request,socket);sockets-=socket
            }}}catch(error:Throwable){if(!server.isClosed)failure=error}
        }
        override fun close(){server.close();sockets.forEach{it.close()};worker.join(1000);failure?.let{throw AssertionError("Fake loopback failed",it)}}
    }
    companion object {private fun Socket.reply(status:Int,body:String){val bytes=body.toByteArray(Charsets.UTF_8);getOutputStream().apply{
        write("HTTP/1.1 $status Test\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: ${bytes.size}\r\nConnection: close\r\n\r\n".toByteArray());write(bytes);flush()}}}
}
