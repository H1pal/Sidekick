package dev.sidekick.integration

import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.StandardCopyOption
import java.util.jar.Attributes
import java.util.jar.JarEntry
import java.util.jar.JarOutputStream
import java.util.jar.Manifest
import javax.tools.ToolProvider

/** Copies only the committed sample and supplies a native IDEA Java/JUnit project, without Maven test execution. */
internal object OwnedSample {
    const val sdkName = "Sidekick Integration JDK"
    val sdkHome: Path get() = OwnedStarter.root.resolve("jdk/Home")
    fun prepare(name: String): Path {
        val source = Path.of(checkNotNull(System.getProperty("sidekick.integration.samples"))).toRealPath()
        val target = Files.createDirectories(OwnedStarter.root.resolve("projects/$name"))
        // Copy only sample sources, never an existing IDEA workspace or imported build model.
        val javaRoot = source.resolve("src/test/java")
        Files.walk(javaRoot).use { paths -> paths.filter { Files.isRegularFile(it) && it.toString().endsWith(".java") }.forEach {
            val relative = source.relativize(it)
            val output = target.resolve(relative)
            Files.createDirectories(output.parent)
            Files.copy(it, output, StandardCopyOption.REPLACE_EXISTING)
            check(Files.mismatch(it, output) == -1L)
        } }
        // Keep the original dependency declaration as evidence without asking IDEA to import Maven.
        Files.copy(source.resolve("pom.xml"), target.resolve("sample-pom.reference.xml"), StandardCopyOption.REPLACE_EXISTING)
        val lib = Files.createDirectories(target.resolve("lib"))
        listOf(org.junit.Assert::class.java, org.hamcrest.Matcher::class.java).forEach {
            val jar = Path.of(it.protectionDomain.codeSource.location.toURI())
            Files.copy(jar, lib.resolve(jar.fileName), StandardCopyOption.REPLACE_EXISTING)
        }
        fun write(relative: String, content: String) { val p = target.resolve(relative); Files.createDirectories(p.parent); Files.writeString(p, content) }
        write(".idea/.name", name)
        write(".idea/modules.xml", """<project version="4"><component name="ProjectModuleManager"><modules><module fileurl="file://${'$'}PROJECT_DIR${'$'}/sample.iml" filepath="${'$'}PROJECT_DIR${'$'}/sample.iml"/></modules></component></project>""")
        write(".idea/misc.xml", """<project version="4"><component name="ProjectRootManager" version="2" languageLevel="JDK_25" project-jdk-name="$sdkName" project-jdk-type="JavaSDK"><output url="file://${'$'}PROJECT_DIR${'$'}/out"/></component></project>""")
        val libraries = Files.list(lib).use { ps -> ps.map { "<root url=\"jar://${'$'}MODULE_DIR${'$'}/lib/${it.fileName}!/\"/>" }.toList().joinToString("") }
        write("sample.iml", """<module type="JAVA_MODULE" version="4"><component name="NewModuleRootManager" inherit-compiler-output="true"><exclude-output/><content url="file://${'$'}MODULE_DIR${'$'}"><sourceFolder url="file://${'$'}MODULE_DIR${'$'}/src/test/java" isTestSource="true"/><excludeFolder url="file://${'$'}MODULE_DIR${'$'}/target"/></content><orderEntry type="inheritedJdk"/><orderEntry type="sourceFolder" forTests="false"/><orderEntry type="module-library" scope="TEST"><library><CLASSES>$libraries</CLASSES><JAVADOC/><SOURCES/></library></orderEntry></component></module>""")
        write(".idea/compiler.xml", """<project version="4"><component name="CompilerConfiguration"><bytecodeTargetLevel target="25"/></component></project>""")
        val earlyAgent = earlyExitAgent()
        val cases = listOf("PassScenario", "FailScenario", "CancelScenario", "ZeroScenario", "IgnoredScenario", "MissingResultScenario", "EarlyProtocolExit", "ProcessErrorScenario")
        (cases + listOf("ConcurrentOne", "ConcurrentTwo", "ConcurrentThree")).forEach { config ->
            val clazz = when { config.startsWith("Concurrent") -> "CancelScenario"; config == "EarlyProtocolExit" || config == "ProcessErrorScenario" -> "PassScenario"; else -> config }
            val agentArgument = if (config == "ProcessErrorScenario") "=17" else ""
            val vm = if (config == "EarlyProtocolExit" || config == "ProcessErrorScenario") "<option name=\"VM_PARAMETERS\" value=\"-javaagent:&amp;quot;${earlyAgent}${agentArgument}&amp;quot;\"/>".replace("&amp;quot;", "&quot;") else ""
            write(".run/$config.run.xml", """<component name="ProjectRunConfigurationManager"><configuration default="false" name="$config" type="JUnit" factoryName="JUnit" allowRunningInParallel="true"><module name="sample"/><option name="MAIN_CLASS_NAME" value="dev.sidekick.sample.$clazz"/><option name="TEST_OBJECT" value="class"/>$vm<method v="2"><option name="Make" enabled="true"/></method></configuration></component>""")
        }
        return target
    }
    private fun earlyExitAgent(): Path {
        val dir = Files.createDirectories(OwnedStarter.root.resolve("early-exit-agent"))
        val source = dir.resolve("EarlyExitAgent.java")
        OwnedSample::class.java.getResourceAsStream("/fixtures/EarlyExitAgent.java.txt").use {
            Files.write(source, checkNotNull(it).readAllBytes())
        }
        val classes = Files.createDirectories(dir.resolve("classes"))
        val compiler = checkNotNull(ToolProvider.getSystemJavaCompiler()) { "A full JDK is required for the test-only early-exit agent" }
        check(compiler.run(null, null, null, "-d", classes.toString(), source.toString()) == 0)
        val manifest = Manifest().apply {
            mainAttributes[Attributes.Name.MANIFEST_VERSION] = "1.0"
            mainAttributes.putValue("Premain-Class", "dev.sidekick.integration.fixture.EarlyExitAgent")
        }
        val jar = dir.resolve("early-exit-agent.jar")
        JarOutputStream(Files.newOutputStream(jar), manifest).use { out ->
            val entry = "dev/sidekick/integration/fixture/EarlyExitAgent.class"
            out.putNextEntry(JarEntry(entry)); Files.copy(classes.resolve(entry), out); out.closeEntry()
        }
        return jar
    }

}
