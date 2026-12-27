package dev.sidekick.integration

import com.intellij.ide.starter.ci.CIServer
import com.intellij.ide.starter.ci.NoCIServer
import com.intellij.ide.starter.di.di
import com.intellij.ide.starter.ide.DefaultIdeDistributionFactory
import com.intellij.ide.starter.ide.IdeInstaller
import com.intellij.ide.starter.ide.IDETestContext
import com.intellij.ide.starter.models.IdeInfo
import com.intellij.ide.starter.models.TestCase
import com.intellij.ide.starter.path.GlobalPaths
import com.intellij.ide.starter.project.ProjectInfoSpec
import com.intellij.ide.starter.runner.Starter
import com.intellij.platform.testFramework.teamCity.TeamCityReporter
import com.intellij.tools.ide.starter.product.idea.ultimate.IdeaUltimate
import org.kodein.di.DI
import org.kodein.di.bindSingleton
import java.nio.file.Files
import java.nio.file.Path
import java.util.concurrent.CopyOnWriteArrayList

/** Every mutable Starter/IDE path belongs to this worktree, including an APFS clone of the IDE. */
internal object OwnedStarter {
    val root: Path = Path.of(checkNotNull(System.getProperty("sidekick.integration.root"))).toAbsolutePath().normalize()
    private val errors = CopyOnWriteArrayList<String>()
    init {
        check(root.endsWith("build/integration-owned"))
        Files.createDirectories(root)
        val original = di
        di = DI {
            extend(original)
            bindSingleton<GlobalPaths>(overrides = true) { object : GlobalPaths(root) {} }
            bindSingleton<CIServer>(overrides = true) {
                object : CIServer by NoCIServer {
                    override fun reportTestFailure(testName: String, message: String, details: String,
                        linkToLogs: String?, kind: TeamCityReporter.SyntheticTestKind, generifyTestName: Boolean) {
                        errors += "$testName: $message\n$details"
                        throw AssertionError("IDE error: $testName: $message")
                    }
                }
            }
        }
    }
    fun ide(): IdeInfo = IdeInfo.IdeaUltimate.copy(getInstaller = {
        object : IdeInstaller {
            override suspend fun install(ideInfo: IdeInfo): Pair<String, com.intellij.ide.starter.ide.InstalledIde> {
                val directory = root.resolve("ide")
                check(Files.isDirectory(directory.resolve("IntelliJ IDEA.app/Contents"))) { "Prepare the owned IDE clone first" }
                check(!Files.isSymbolicLink(directory.resolve("IntelliJ IDEA.app")))
                val installed = DefaultIdeDistributionFactory.installIDE(directory, "idea")
                check(installed.build == "262.10315.125")
                check(installed.installationPath.toRealPath().startsWith(root.toRealPath()))
                return installed.build to installed
            }
        }
    })
    fun context(name: String, testCase: TestCase<out ProjectInfoSpec>): IDETestContext {
        val context = Starter.newContext(name, testCase)
        listOf(context.paths.testHome, context.paths.configDir, context.paths.systemDir,
            context.paths.pluginsDir, context.paths.tempDir).forEach {
                check(it.toAbsolutePath().normalize().startsWith(root))
                check(Files.createDirectories(it).toRealPath().startsWith(root.toRealPath()))
            }
        context.pluginConfigurator.installPluginFromPath(Path.of(checkNotNull(System.getProperty("path.to.build.plugin"))))
        return context.disableLoadShellEnv().disableReportingStatisticsToProduction().applyVMOptionsPatch {
            addSystemProperty("user.home", Files.createDirectories(root.resolve("home")))
            addSystemProperty("idea.config.import.enabled", false)
        }
    }
    fun assertNoIdeErrors() { check(errors.isEmpty()) { errors.joinToString("\n") } }
}
