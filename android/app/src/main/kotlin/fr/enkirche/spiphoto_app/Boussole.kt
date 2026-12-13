package fr.enkirche.spiphoto_app

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.SystemClock
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin

/**
 * Boussole de l'outil heure dorée : cap du téléphone (degrés depuis le nord
 * magnétique, vers l'est) envoyé à Flutter par l'EventChannel
 * « fr.enkirche/boussole ».
 *
 * Capteur TYPE_ROTATION_VECTOR (fusion accéléromètre, gyroscope,
 * magnétomètre) ; le magnétomètre est aussi écouté pour sa seule précision
 * (étalonnage). Les capteurs ne tournent que pendant l'écoute côté Flutter :
 * l'écran les coupe quand il n'est pas affiché.
 *
 * Cap : direction du haut de l'écran quand le téléphone est à plat, du dos
 * (objectif) quand il est tenu debout ; les deux projections horizontales
 * pointent dans la même direction, le passage de l'une à l'autre est donc
 * continu. L'orientation de l'écran (paysage) est prise en compte.
 *
 * Événements : {"disponible": false} sans capteur, sinon
 * {"disponible": true, "cap": Double, "precision": Int (0 à 3)}.
 */
class Boussole(
    context: Context,
    private val rotationEcran: () -> Int,
) : EventChannel.StreamHandler, SensorEventListener {

    private val capteurs =
        context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val rotation: Sensor? =
        capteurs.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
    private val magnetometre: Sensor? =
        capteurs.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)

    private var sortie: EventChannel.EventSink? = null
    private val matrice = FloatArray(9)

    // Lissage sur le cercle : moyenne glissante du sinus et du cosinus.
    private var sinLisse = 0.0
    private var cosLisse = 0.0
    private var premiere = true

    private var precision = SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM
    private var dernierEnvoi = 0L
    private var dernierCap = Double.NaN

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sortie = events
        if (rotation == null || magnetometre == null) {
            events.success(mapOf("disponible" to false))
            return
        }
        premiere = true
        dernierCap = Double.NaN
        capteurs.registerListener(this, rotation, SensorManager.SENSOR_DELAY_UI)
        capteurs.registerListener(
            this, magnetometre, SensorManager.SENSOR_DELAY_NORMAL
        )
    }

    override fun onCancel(arguments: Any?) {
        capteurs.unregisterListener(this)
        sortie = null
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD) precision = accuracy
    }

    override fun onSensorChanged(event: SensorEvent) {
        when (event.sensor.type) {
            Sensor.TYPE_MAGNETIC_FIELD -> {
                precision = event.accuracy
                return
            }
            Sensor.TYPE_ROTATION_VECTOR -> Unit
            else -> return
        }

        SensorManager.getRotationMatrixFromVector(matrice, event.values)
        // Colonnes de la matrice : axes du téléphone dans le repère
        // (est, nord, haut). Haut de l'écran selon sa rotation.
        val (hautX, hautY) = when (rotationEcran()) {
            Surface.ROTATION_90 -> Pair(-matrice[0], -matrice[3])
            Surface.ROTATION_180 -> Pair(-matrice[1], -matrice[4])
            Surface.ROTATION_270 -> Pair(matrice[0], matrice[3])
            else -> Pair(matrice[1], matrice[4])
        }
        // Dos du téléphone (−Z).
        val dosX = -matrice[2]
        val dosY = -matrice[5]
        val (est, nord) =
            if (hypot(hautX.toDouble(), hautY.toDouble()) >=
                hypot(dosX.toDouble(), dosY.toDouble())
            ) Pair(hautX, hautY) else Pair(dosX, dosY)
        val angle = atan2(est.toDouble(), nord.toDouble())

        if (premiere) {
            sinLisse = sin(angle)
            cosLisse = cos(angle)
            premiere = false
        } else {
            sinLisse += LISSAGE * (sin(angle) - sinLisse)
            cosLisse += LISSAGE * (cos(angle) - cosLisse)
        }
        val cap = (Math.toDegrees(atan2(sinLisse, cosLisse)) + 360.0) % 360.0

        // Au plus 20 envois par seconde, et seulement si le cap a bougé.
        val maintenant = SystemClock.elapsedRealtime()
        val ecart = if (dernierCap.isNaN()) 360.0
        else abs(((cap - dernierCap + 540.0) % 360.0) - 180.0)
        if (maintenant - dernierEnvoi < 50 || ecart < 0.3) return
        dernierEnvoi = maintenant
        dernierCap = cap
        sortie?.success(
            mapOf("disponible" to true, "cap" to cap, "precision" to precision)
        )
    }

    companion object {
        const val CANAL = "fr.enkirche/boussole"
        private const val LISSAGE = 0.15
    }
}
