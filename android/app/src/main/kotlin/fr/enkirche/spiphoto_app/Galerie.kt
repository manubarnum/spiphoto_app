package fr.enkirche.spiphoto_app

import android.content.ContentValues
import android.content.Context
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/// Enregistrement d'une photo de l'outil Prise de vue dans la galerie, par
/// MediaStore (dossier Images/SPIPHOTO) : aucune permission de stockage à
/// partir d'Android 10. Avant, l'enregistrement est refusé (le partage
/// reste possible).
class Galerie(private val context: Context) : MethodChannel.MethodCallHandler {
    companion object {
        const val CANAL = "fr.enkirche/galerie"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "enregistrer") {
            result.notImplemented()
            return
        }
        val octets = call.argument<ByteArray>("octets")
        val nom = call.argument<String>("nom")
        if (octets == null || nom == null) {
            result.error("ARGUMENTS", "Octets ou nom manquants", null)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error("ANCIEN_ANDROID", "Android 10 ou plus requis", null)
            return
        }
        CoroutineScope(Dispatchers.Main).launch {
            try {
                withContext(Dispatchers.IO) { enregistrer(octets, nom) }
                result.success(null)
            } catch (e: Exception) {
                result.error("ECHEC", e.message, null)
            }
        }
    }

    private fun enregistrer(octets: ByteArray, nom: String) {
        val resolver = context.contentResolver
        val valeurs = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, nom)
            put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
            put(MediaStore.Images.Media.RELATIVE_PATH,
                "${Environment.DIRECTORY_PICTURES}/SPIPHOTO")
            // Invisible des autres applis tant que l'écriture n'est pas finie.
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val uri = resolver.insert(
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI, valeurs)
            ?: throw IllegalStateException("Insertion refusée")
        try {
            resolver.openOutputStream(uri)?.use { it.write(octets) }
                ?: throw IllegalStateException("Écriture impossible")
            valeurs.clear()
            valeurs.put(MediaStore.Images.Media.IS_PENDING, 0)
            resolver.update(uri, valeurs, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
    }
}
