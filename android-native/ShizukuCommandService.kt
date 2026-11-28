package com.jarvis.jarvis_omega

import java.io.BufferedReader
import java.io.InputStreamReader

class ShizukuCommandService : IJarvisCommandService.Stub() {
    override fun runCommand(command: String): String {
        val process = ProcessBuilder("sh", "-c", command)
            .redirectErrorStream(true)
            .start()
        val output = BufferedReader(InputStreamReader(process.inputStream)).readText().trim()
        val exitCode = process.waitFor()
        return "$exitCode\n$output"
    }

    override fun destroy() {
        System.exit(0)
    }
}
