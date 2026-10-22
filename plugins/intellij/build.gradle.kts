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
    }
    testImplementation("junit:junit:4.13.2")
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
