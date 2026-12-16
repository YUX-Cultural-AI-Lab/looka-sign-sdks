import com.vanniktech.maven.publish.SonatypeHost

plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
    id("com.vanniktech.maven.publish")
}

val sdkVersion = property("VERSION_NAME") as String

android {
    namespace = "com.getlooka.sign"
    compileSdk = 35

    defaultConfig {
        minSdk = 24
        consumerProguardFiles("consumer-rules.pro")
        buildConfigField("String", "SDK_VERSION", "\"$sdkVersion\"")
    }
    buildFeatures { buildConfig = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    testOptions { unitTests.isReturnDefaultValues = true }
}

kotlin { explicitApi() }

dependencies {
    implementation("androidx.activity:activity:1.9.3")
    implementation("androidx.core:core:1.13.1")
    implementation("androidx.webkit:webkit:1.12.1")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
}

mavenPublishing {
    publishToMavenCentral(SonatypeHost.CENTRAL_PORTAL)
    // GPG key is passed at release time (ORG_GRADLE_PROJECT_signingInMemoryKey).
    if (providers.gradleProperty("signingInMemoryKey").isPresent) signAllPublications()
    coordinates("com.getlooka", "sign-android", sdkVersion)
    pom {
        name.set("LOOKA Sign for Android")
        description.set("Opens a LOOKA Sign consent signing link full screen and returns the result.")
        url.set("https://github.com/YUX-Cultural-AI-Lab/looka-sign-sdks")
        licenses {
            license {
                name.set("MIT")
                url.set("https://opensource.org/licenses/MIT")
            }
        }
        developers {
            developer {
                id.set("getlooka")
                name.set("LOOKA")
                url.set("https://getlooka.com")
            }
        }
        scm {
            url.set("https://github.com/YUX-Cultural-AI-Lab/looka-sign-sdks")
            connection.set("scm:git:https://github.com/YUX-Cultural-AI-Lab/looka-sign-sdks.git")
            developerConnection.set("scm:git:ssh://git@github.com/YUX-Cultural-AI-Lab/looka-sign-sdks.git")
        }
    }
}
