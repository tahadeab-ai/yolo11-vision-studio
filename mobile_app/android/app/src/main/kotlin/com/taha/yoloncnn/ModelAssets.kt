package com.taha.yoloncnn

import android.content.Context
import android.content.res.AssetManager
import android.content.res.Configuration
import android.content.res.loader.ResourcesLoader
import android.content.res.loader.ResourcesProvider
import android.os.Build
import java.io.File
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

// The existing JNI loader consumes AAssetManager, not filesystem paths.
class ModelAssets(private val context: Context) {
    val root = File(context.filesDir, "models")
    private val mounted = mutableMapOf<Int, AssetManager>()

    fun mount(task: Int) {
        val suffix = listOf("", "_seg", "_pose", "_cls", "_obb")[task]
        val directory = File(root, task.toString())
        val files = listOf("bin", "param").map {
            File(directory, "assets/yolo11n$suffix.ncnn.$it")
        }
        val manager = if (Build.VERSION.SDK_INT >= 30) {
            val loader = ResourcesLoader()
            loader.addProvider(ResourcesProvider.loadFromDirectory(directory.path, null))
            val isolated = context.createConfigurationContext(Configuration()).resources
            isolated.addLoaders(loader)
            isolated.assets
        } else {
            // Pre-R Android has no public ResourcesLoader API. Only mount the
            // two verified data entries, never a downloaded executable archive.
            val archive = File(directory, "models.zip")
            ZipOutputStream(archive.outputStream().buffered()).use { zip ->
                zip.setLevel(0)
                for (file in files) {
                    zip.putNextEntry(ZipEntry("assets/" + file.name))
                    file.inputStream().use { it.copyTo(zip) }
                    zip.closeEntry()
                }
            }
            val type = AssetManager::class.java
            val manager = type.getConstructor().newInstance()
            val cookie = type.getMethod("addAssetPath", String::class.java)
                .invoke(manager, archive.path) as Int
            check(cookie != 0)
            manager
        }
        for (file in files) manager.open(file.name).use { check(it.available() == file.length().toInt()) }
        mounted[task] = manager
    }

    operator fun get(task: Int) = mounted.getValue(task)
}
