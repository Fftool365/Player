package dev.musicplayer.aurora_player

import android.content.ContentUris
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    private val pool = Executors.newFixedThreadPool(3)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "aurora/media")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "songs" -> pool.execute {
                        try {
                            val list = querySongs()
                            runOnUiThread { result.success(list) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("query", e.message, null) }
                        }
                    }
                    "art" -> {
                        val id = (call.argument<Number>("id") ?: 0).toLong()
                        val albumId = (call.argument<Number>("albumId") ?: 0).toLong()
                        val size = call.argument<Int>("size") ?: 400
                        pool.execute {
                            val bytes = loadArt(id, albumId, size)
                            runOnUiThread { result.success(bytes) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun audioUri(): Uri =
        if (Build.VERSION.SDK_INT >= 29)
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        else MediaStore.Audio.Media.EXTERNAL_CONTENT_URI

    private fun querySongs(): List<Map<String, Any?>> {
        val base = audioUri()
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
        )
        val selection = "${MediaStore.Audio.Media.IS_RINGTONE} = 0 AND ${MediaStore.Audio.Media.IS_NOTIFICATION} = 0 AND ${MediaStore.Audio.Media.IS_ALARM} = 0 AND ${MediaStore.Audio.Media.DURATION} >= 20000"
        val out = ArrayList<Map<String, Any?>>()
        contentResolver.query(base, projection, selection, null, "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC")
            ?.use { c ->
                val iId = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                val iTitle = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
                val iArtist = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
                val iAlbum = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
                val iAlbumId = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
                val iDur = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
                while (c.moveToNext()) {
                    val id = c.getLong(iId)
                    out.add(
                        mapOf(
                            "id" to id,
                            "title" to c.getString(iTitle),
                            "artist" to c.getString(iArtist),
                            "album" to c.getString(iAlbum),
                            "albumId" to c.getLong(iAlbumId),
                            "duration" to c.getLong(iDur),
                            "uri" to ContentUris.withAppendedId(base, id).toString(),
                        )
                    )
                }
            }
        return out
    }

    private fun loadArt(id: Long, albumId: Long, size: Int): ByteArray? = try {
        val bmp: Bitmap? = if (Build.VERSION.SDK_INT >= 29) {
            val uri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)
            contentResolver.loadThumbnail(uri, Size(size, size), null)
        } else {
            val uri = ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), albumId)
            contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) }
        }
        bmp?.let {
            val o = ByteArrayOutputStream()
            it.compress(Bitmap.CompressFormat.JPEG, 88, o)
            o.toByteArray()
        }
    } catch (e: Exception) {
        null
    }
}
