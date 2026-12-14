package fr.enkirche.spiphoto_app

import android.content.Context
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.os.Build
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/// Objectifs du téléphone pour l'outil Capteurs et focales : focale réelle et
/// dimensions utiles du capteur de chaque caméra, lues dans ses
/// caractéristiques Camera2. La caméra n'est pas ouverte : aucune
/// permission n'est demandée.
///
/// Les caméras physiques d'une caméra logique (ultra grand-angle,
/// téléobjectif regroupés derrière la caméra principale) sont lues aussi
/// quand le constructeur les expose.
class Objectifs(private val context: Context) : MethodChannel.MethodCallHandler {
    companion object {
        const val CANAL = "fr.enkirche/objectifs"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "lister") {
            result.notImplemented()
            return
        }
        try {
            result.success(lister())
        } catch (e: Exception) {
            result.error("ECHEC", e.message, null)
        }
    }

    private fun lister(): List<Map<String, Any>> {
        val manager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
        val objectifs = mutableListOf<Map<String, Any>>()
        val vus = mutableSetOf<String>()

        fun ajouter(id: String, c: CameraCharacteristics, sens: Int?, logique: Boolean) {
            if (!vus.add(id)) return
            val focales = c.get(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)
            val taille = c.get(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE)
            if (focales == null || focales.isEmpty() || taille == null) return
            // Zone utile : la matrice active peut être plus petite que la
            // matrice de pixels décrite par la taille physique.
            val pixels = c.get(CameraCharacteristics.SENSOR_INFO_PIXEL_ARRAY_SIZE)
            val actifs = c.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE)
            var largeur = taille.width.toDouble()
            var hauteur = taille.height.toDouble()
            if (pixels != null && actifs != null && pixels.width > 0 && pixels.height > 0) {
                largeur *= actifs.width().toDouble() / pixels.width
                hauteur *= actifs.height().toDouble() / pixels.height
            }
            objectifs.add(
                mapOf(
                    "id" to id,
                    "sens" to when (sens) {
                        CameraCharacteristics.LENS_FACING_BACK -> "arriere"
                        CameraCharacteristics.LENS_FACING_FRONT -> "avant"
                        else -> "externe"
                    },
                    "focales" to focales.map { it.toDouble() },
                    "largeur" to largeur,
                    "hauteur" to hauteur,
                    // Caméra logique : regroupe des caméras physiques, déjà
                    // listées à part quand le constructeur les expose.
                    "logique" to logique,
                )
            )
        }

        for (id in manager.cameraIdList) {
            val c = manager.getCameraCharacteristics(id)
            val sens = c.get(CameraCharacteristics.LENS_FACING)
            val physiques =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) c.physicalCameraIds
                else emptySet()
            ajouter(id, c, sens, physiques.isNotEmpty())
            for (physique in physiques) {
                ajouter(physique, manager.getCameraCharacteristics(physique), sens, false)
            }
        }
        return objectifs
    }
}
