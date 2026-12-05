import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.github.arrclient.app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.arrclient.app"
        minSdk = 26
        targetSdk = 37
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val keyPropertiesFile = rootProject.file("key.properties")
    if (keyPropertiesFile.exists()) {
        val keyProperties = Properties()
        keyPropertiesFile.reader().use { keyProperties.load(it) }
        val names = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        val missing = names.filter { keyProperties.getProperty(it).isNullOrBlank() }
        if (missing.isNotEmpty()) {
            throw GradleException("$keyPropertiesFile has no value for: ${missing.joinToString()}")
        }
        val keystore = file(keyProperties.getProperty("storeFile"))
        if (!keystore.isFile) {
            throw GradleException("$keyPropertiesFile: there is no keystore at $keystore")
        }
        val releaseKey =
            signingConfigs.create("release") {
                storeFile = keystore
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        buildTypes.getByName("release") { signingConfig = releaseKey }
    }
}

androidComponents {
    onVariants(selector().withName("release")) { variant ->
        val classpath = variant.runtimeConfiguration.incoming.resolutionResult.rootComponent
        val list = rootProject.file("release_dependencies.txt")
        val listCheck =
            tasks.register("checkReleaseDependencies") {
                doLast {
                    val seen = mutableSetOf<ResolvedComponentResult>()
                    fun visit(component: ResolvedComponentResult) {
                        if (!seen.add(component)) return
                        component.dependencies
                            .filterIsInstance<ResolvedDependencyResult>()
                            .filterNot { it.isConstraint }
                            .forEach { visit(it.selected) }
                    }
                    visit(classpath.get())
                    val unresolved =
                        seen.flatMap { it.dependencies }.filterIsInstance<UnresolvedDependencyResult>()
                    check(unresolved.isEmpty()) {
                        "Unresolved dependencies: ${unresolved.map { it.requested }}"
                    }
                    val shipped =
                        seen
                            .mapNotNull { it.id as? ModuleComponentIdentifier }
                            .filter { it.group != "io.flutter" }
                            .map { "${it.group}:${it.module}:${it.version}" }
                            .toSet()
                    val listed =
                        list
                            .readLines()
                            .filter { it.isNotBlank() && !it.startsWith("#") }
                            .map { it.substringBefore(' ') }
                            .toSet()
                    if (shipped != listed) {
                        throw GradleException(
                            "$list does not match the release runtime classpath.\n" +
                                "Not listed: ${(shipped - listed).sorted()}\n" +
                                "No longer used: ${(listed - shipped).sorted()}\n" +
                                "Read the top of that file before changing it.",
                        )
                    }
                }
            }
        tasks.matching { it.name == "preBuild" }.configureEach { dependsOn(listCheck) }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
