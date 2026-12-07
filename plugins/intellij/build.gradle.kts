import org.jetbrains.intellij.platform.gradle.TestFrameworkType

plugins {
    kotlin("jvm") version "2.3.20"
    id("org.jetbrains.intellij.platform") version "2.19.0"
}
// Explicit empty ideaPath selects the official SDK even on a Mac with IDEA installed.
val localIdeaPath = providers.gradleProperty("ideaPath")
    .orElse(providers.environmentVariable("IDEA_HOME"))
    .orElse(providers.provider {
        "/Applications/IntelliJ IDEA.app".takeIf { file(it).isDirectory } ?: ""
    }).get().takeIf { it.isNotBlank() }
val ideaVersion = "2026.2.2"

val integrationTestSources = sourceSets.create("integrationTest") {
    compileClasspath += sourceSets.main.get().output
    runtimeClasspath += sourceSets.main.get().output
}
configurations.named(integrationTestSources.implementationConfigurationName) {
    extendsFrom(configurations.testImplementation.get())
}

group = "dev.sidekick"
version = "0.1.0-dev"
repositories { mavenCentral(); intellijPlatform { defaultRepositories() } }
dependencies {
    intellijPlatform {
        if (localIdeaPath != null) local(localIdeaPath) else intellijIdea(ideaVersion)
        bundledPlugin("com.intellij.java")
        bundledPlugin("JUnit")
        bundledPlugin("intellij.testRunner.plugin")
        pluginVerifier()
        testFramework(TestFrameworkType.Starter, version = "262.10315.125", configurationName = "integrationTestImplementation")
    }
    testImplementation("junit:junit:4.13.2")
    // Versions match the actual 262.10315.125 Starter POM; these never enter the plugin distribution.
    add("integrationTestImplementation", "org.junit.jupiter:junit-jupiter:5.14.4")
    add("integrationTestRuntimeOnly", "org.jetbrains.kotlin:kotlin-stdlib:2.4.0")
    add("integrationTestRuntimeOnly", "org.jetbrains.teamcity:serviceMessages:2024.07")
    add("integrationTestImplementation", "org.kodein.di:kodein-di-jvm:7.26.1")
    add("integrationTestImplementation", "org.jetbrains.intellij.deps.kotlinx:kotlinx-coroutines-core-jvm:1.10.2-intellij-1")
}
kotlin { jvmToolchain(25) }
intellijPlatform {
    pluginVerification {
        ides {
            if (localIdeaPath != null) local(localIdeaPath) else current()
        }
    }
    pluginConfiguration {
        name = "Sidekick Dev"
        ideaVersion { sinceBuild = "262.10315.125"; untilBuild = "262.*" }
    }
}
sourceSets.test { resources.srcDir("../../contracts/fixtures") }
tasks.test { useJUnit() }

// Starter owns a separate IDE; this task is intentionally separate from ordinary JUnit4 tests.
val integrationTest by intellijPlatformTesting.testIdeUi.registering {
    sandboxDirectory.set(layout.buildDirectory.dir("integration-sandbox"))
    task {
        testClassesDirs = integrationTestSources.output.classesDirs
        classpath = integrationTestSources.runtimeClasspath
        useJUnitPlatform()
        maxParallelForks = 1
        systemProperty("sidekick.integration.root", providers.gradleProperty("sidekick.integration.root").getOrElse(layout.buildDirectory.dir("integration-owned").get().asFile.absolutePath))
        systemProperty("sidekick.integration.samples", rootProject.file("../../samples/junit").absolutePath)
        testLogging { events("passed", "failed", "skipped") }
    }
}
