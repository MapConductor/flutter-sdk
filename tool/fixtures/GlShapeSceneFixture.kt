package com.mapconductor.core.shapetile

// Compile with Android Core's GlShapeScene.kt and InternalMapConductorApi.kt.
// Emits a deterministic reference for the Dart scene-buffer tests.
fun main() {
    val scene = GlShapeScene(64)
    scene.addCircle(10f, 10f, 3f, 2f, 0x809933FF.toInt(), 0xFF113355.toInt(), 0)
    scene.addCircle(40f, 40f, 1f, 1f, -1, 0, 1)
    scene.addCircle(-50f, -50f, 1f, 1f, -1, 0, 0)
    scene.addPolygon(
        listOf(floatArrayOf(4f, 4f, 24f, 4f, 24f, 24f, 4f, 24f),
               floatArrayOf(8f, 8f, 8f, 12f, 12f, 8f)),
        0x77AA4422, 0x99AABBCC.toInt(), 2f,
    )
    scene.addLine(floatArrayOf(1f, 2f, 4f, 6f, 4f, 6f), 0x88773311.toInt(), 3f)
    scene.addLineDot(24f, 32f, 2f, -1)
    scene.finish()
    fun floats(v: GlShapeScene.Floats) = v.data.take(v.size)
    fun range(r: IntRange) = listOf(r.first, r.last + 1)
    val fields = linkedMapOf(
        "fill" to floats(scene.fill),
        "stroke" to floats(scene.stroke),
        "fillCovers" to floats(scene.fillCovers),
        "strokeCovers" to floats(scene.strokeCovers),
        "circles" to floats(scene.circles),
        "lineVertices" to floats(scene.lineVertices),
        "lineColors" to scene.lineColors.data.take(scene.lineColors.size),
        "batches" to scene.batches.map {
            listOf(range(it.fill), range(it.fillCovers), range(it.circles), range(it.stroke), range(it.strokeCovers))
        },
    )
    println(fields.entries.joinToString(",\n", "{\n", "\n}") { "  \"${it.key}\": ${it.value}" })
}
