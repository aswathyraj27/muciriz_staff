plugins {
    // Add the dependency for the Google services Gradle plugin
    id("com.google.gms.google-services") version "4.5.0" apply false
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    afterEvaluate {
        if (plugins.hasPlugin("com.android.library")) {
            val androidExt = extensions.findByName("android")
            val getCompileSdk = androidExt?.javaClass?.methods?.firstOrNull {
                it.name == "getCompileSdk" && it.parameterCount == 0
            }
            val currentSdk = getCompileSdk?.invoke(androidExt) as? Int
            if (currentSdk != null && currentSdk < 34) {
                val setCompileSdk = androidExt?.javaClass?.methods?.firstOrNull {
                    it.name == "setCompileSdk" && it.parameterCount == 1 &&
                        (it.parameterTypes[0] == Int::class.javaObjectType || it.parameterTypes[0] == Int::class.javaPrimitiveType)
                }
                setCompileSdk?.invoke(androidExt, 36)
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

// AGP 9.3 Lint uses Java 21's List.removeLast(); disable lintVital tasks when building with JDK 17.
subprojects {
    tasks.matching { it.name.contains("lintVital") }.configureEach {
        enabled = false
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
