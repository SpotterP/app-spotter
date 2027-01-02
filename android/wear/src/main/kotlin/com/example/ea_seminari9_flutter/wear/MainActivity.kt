package com.example.ea_seminari9_flutter.wear

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.speech.RecognizerIntent
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay

// La app del reloj Wear OS (tarjeta app-spotter#191). Enseña el ejercicio que toca, la serie y el
// descanso, cuenta las repeticiones con un toque y apunta el RPE y, si el reloj deja, una nota.
// Todo lo apunta el móvil: el reloj solo manda lo que toca y vuelve a pintar lo que le llega.
class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { WatchApp() }
    }
}

// Las pantallas del reloj, en el orden en que se pasan al apuntar una serie
enum class WatchScreen { Workout, Reps, Rpe, Note }

// El fondo y el color de las letras del reloj
private val background = Color(0xFF111318)
private val accent = Color(0xFF7DD3FC)
private val onDark = Color(0xFFF4F5F7)
private val muted = Color(0xFF9AA0AA)
private val surface = Color(0xFF1C1F26)

@Composable
fun WatchApp() {
    val context = LocalContext.current

    // El entreno en curso tal como lo ve el reloj (null si el móvil no tiene ningún entreno abierto)
    var snapshot by remember { mutableStateOf<WatchSnapshot?>(null) }
    var screen by remember { mutableStateOf(WatchScreen.Workout) }
    // Lo que se apunta en esta serie
    var reps by remember { mutableIntStateOf(0) }
    var rpe by remember { mutableStateOf<Int?>(null) }
    var note by remember { mutableStateOf<String?>(null) }
    // Series que esperan a que el móvil responda
    var pending by remember { mutableIntStateOf(0) }
    // Reloj interno para la cuenta atrás del descanso y para reintentar el envío
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }

    DisposableEffect(Unit) {
        WearLink.listen(context) { state -> snapshot = state }
        onDispose { }
    }

    LaunchedEffect(Unit) {
        while (true) {
            now = System.currentTimeMillis()
            // Si hay algo esperando (el móvil estaba lejos), se reintenta cada segundo que pasa
            if (WearLink.pendingCount(context) > 0) WearLink.retry(context)
            pending = WearLink.pendingCount(context)
            delay(1000)
        }
    }

    // Cuando el móvil publica el entreno (o la serie siguiente), se vuelve a la pantalla del entreno
    // y el contador arranca donde lo dejó
    LaunchedEffect(snapshot?.exerciseId, snapshot?.setNumber) {
        screen = WatchScreen.Workout
        reps = snapshot?.startReps ?: 0
        rpe = null
        note = null
    }

    val current = snapshot
    MaterialTheme(colorScheme = darkColorScheme(primary = accent, background = background, surface = surface)) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(background)
                .padding(8.dp),
            contentAlignment = Alignment.Center,
        ) {
            when {
                // Sin entreno abierto en el móvil: no hay nada que apuntar
                current == null -> Message(
                    title = "Sin entrenamiento",
                    detail = "Abre un entreno en el móvil y vuelve al reloj",
                )
                screen == WatchScreen.Reps -> CountReps(
                    snapshot = current,
                    reps = reps,
                    pending = pending,
                    onAdd = { if (reps < 1000) reps++ },
                    onRemove = { if (reps > 0) reps-- },
                    onNext = { screen = WatchScreen.Rpe },
                )
                screen == WatchScreen.Rpe -> ChooseRpe(
                    setNumber = current.setNumber,
                    rpe = rpe,
                    onChoose = { rpe = if (rpe == it) null else it },
                    onNext = { screen = WatchScreen.Note },
                )
                screen == WatchScreen.Note -> WriteNote(
                    rpe = rpe,
                    note = note,
                    onNote = { note = it },
                    onSave = {
                        // La serie va al móvil con su id: si el canal la reenvía, no se apunta dos veces
                        WearLink.send(context, WatchCommand.create(current, reps, rpe, note))
                        pending = WearLink.pendingCount(context)
                        screen = WatchScreen.Workout
                        reps = current.startReps
                        rpe = null
                        note = null
                    },
                )
                else -> WorkoutScreen(
                    snapshot = current,
                    nowMs = now,
                    pending = pending,
                    onStartSet = { screen = WatchScreen.Reps },
                )
            }
        }
    }
}

// La pantalla principal: el ejercicio que toca, la serie, lo previsto, el siguiente ejercicio,
// el descanso y el botón para empezar a contar repeticiones
@Composable
private fun WorkoutScreen(snapshot: WatchSnapshot, nowMs: Long, pending: Int, onStartSet: () -> Unit) {
    val rest = snapshot.restSeconds(nowMs)

    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            snapshot.routineName?.let { Text(it, color = muted, fontSize = 12.sp, maxLines = 1) }
            Text(
                snapshot.exercise,
                color = onDark,
                fontSize = 20.sp,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
                maxLines = 2,
            )
            Text(
                if (snapshot.setTotal == null) "Serie ${snapshot.setNumber}" else "Serie ${snapshot.setNumber} de ${snapshot.setTotal}",
                color = accent,
                fontSize = 14.sp,
            )
            snapshot.plannedReps?.let { Text("$it reps", color = muted, fontSize = 13.sp) }
        }

        // El descanso, si está corriendo o en pausa
        if (rest != null) {
            Text(
                if (snapshot.restState == "paused") "Descanso en pausa" else "Descanso",
                color = muted,
                fontSize = 12.sp,
            )
            Text(formatRest(rest), color = onDark, fontSize = 26.sp, fontWeight = FontWeight.Bold)
        } else {
            snapshot.nextExercise?.let {
                Text("Después: $it", color = muted, fontSize = 12.sp, maxLines = 1, textAlign = TextAlign.Center)
            }
        }

        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Button(
                onClick = onStartSet,
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(24.dp),
                colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = background),
            ) {
                Text("Contar reps", fontSize = 16.sp, fontWeight = FontWeight.Bold)
            }
            // Si hay series esperando al móvil, se dice: no se han perdido
            if (pending > 0) Text("$pending por sincronizar", color = muted, fontSize = 11.sp, modifier = Modifier.padding(top = 4.dp))
        }
    }
}

// El contador de repeticiones: un toque por repetición y "Listo" cuando acaba la serie
@Composable
private fun CountReps(
    snapshot: WatchSnapshot,
    reps: Int,
    pending: Int,
    onAdd: () -> Unit,
    onRemove: () -> Unit,
    onNext: () -> Unit,
) {
    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween,
    ) {
        Text(snapshot.exercise, color = muted, fontSize = 12.sp, maxLines = 1)

        // La zona grande: cada toque cuenta una repetición
        Box(
            modifier = Modifier
                .size(120.dp)
                .background(surface, CircleShape)
                .clickable { onAdd() },
            contentAlignment = Alignment.Center,
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text("$reps", color = onDark, fontSize = 44.sp, fontWeight = FontWeight.Bold)
                Text("toca por rep", color = muted, fontSize = 10.sp)
            }
        }

        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Button(
                onClick = onRemove,
                colors = ButtonDefaults.buttonColors(containerColor = surface, contentColor = muted),
                shape = RoundedCornerShape(20.dp),
            ) { Text("−") }
            Button(
                onClick = onNext,
                colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = background),
                shape = RoundedCornerShape(20.dp),
            ) { Text("Listo", fontWeight = FontWeight.Bold) }
        }
        if (pending > 0) Text("$pending por sincronizar", color = muted, fontSize = 11.sp)
    }
}

// El esfuerzo de la serie, de 1 (poco) a 10 (mucho). Se puede dejar sin apuntar
@Composable
private fun ChooseRpe(setNumber: Int, rpe: Int?, onChoose: (Int) -> Unit, onNext: () -> Unit) {
    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween,
    ) {
        Text("Esfuerzo de la serie $setNumber", color = onDark, fontSize = 14.sp, textAlign = TextAlign.Center)

        // Del 5 al 10, que es lo que se usa en el gimnasio, y el 1 a 4 en otra fila
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            for (value in 1..5) RpeChip(value, rpe, onChoose)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            for (value in 6..10) RpeChip(value, rpe, onChoose)
        }

        Button(
            onClick = onNext,
            modifier = Modifier.fillMaxWidth(),
            colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = background),
            shape = RoundedCornerShape(20.dp),
        ) { Text(if (rpe == null) "Sin esfuerzo" else "Siguiente", fontWeight = FontWeight.Bold) }
    }
}

@Composable
private fun RpeChip(value: Int, chosen: Int?, onChoose: (Int) -> Unit) {
    val selected = chosen == value
    Box(
        modifier = Modifier
            .size(30.dp)
            .background(if (selected) accent else surface, CircleShape)
            .clickable { onChoose(value) },
        contentAlignment = Alignment.Center,
    ) {
        Text("$value", color = if (selected) background else onDark, fontSize = 13.sp, fontWeight = FontWeight.Bold)
    }
}

// La nota de la serie: se dicta si el reloj sabe hacerlo y, si no, se guarda sin nota
@Composable
private fun WriteNote(rpe: Int?, note: String?, onNote: (String?) -> Unit, onSave: () -> Unit) {
    val context = LocalContext.current
    // Solo se enseña el micrófono si el reloj tiene quién reconozca la voz
    val canDictate = remember {
        context.packageManager.queryIntentActivities(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH), 0).isNotEmpty()
    }
    val dictate = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        if (result.resultCode != Activity.RESULT_OK) return@rememberLauncherForActivityResult

        val said = result.data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
        if (!said.isNullOrBlank()) onNote(said.take(200))
    }

    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween,
    ) {
        Text("Nota de la serie", color = onDark, fontSize = 14.sp)
        rpe?.let { Text("Esfuerzo $it", color = accent, fontSize = 12.sp) }

        Text(
            note ?: if (canDictate) "Dicta una nota o guarda la serie sin nota" else "Este reloj no dicta: guarda la serie sin nota",
            color = if (note == null) muted else onDark,
            fontSize = 12.sp,
            textAlign = TextAlign.Center,
            maxLines = 4,
        )

        if (canDictate) {
            Button(
                onClick = {
                    val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                        putExtra(RecognizerIntent.EXTRA_PROMPT, "Nota de la serie")
                    }
                    dictate.launch(intent)
                },
                modifier = Modifier.fillMaxWidth(),
                colors = ButtonDefaults.buttonColors(containerColor = surface, contentColor = accent),
                shape = RoundedCornerShape(20.dp),
            ) { Text(if (note == null) "Dictar" else "Volver a dictar", fontSize = 13.sp) }
        }

        Button(
            onClick = onSave,
            modifier = Modifier.fillMaxWidth(),
            colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = background),
            shape = RoundedCornerShape(20.dp),
        ) { Text("Guardar serie", fontWeight = FontWeight.Bold) }
    }
}

// Un aviso corto a pantalla completa (por ejemplo, cuando el móvil no tiene ningún entreno abierto)
@Composable
private fun Message(title: String, detail: String) {
    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Text(title, color = onDark, fontSize = 18.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
        Text(detail, color = muted, fontSize = 12.sp, textAlign = TextAlign.Center)
    }
}

// Los segundos como 1:30, igual que en el móvil
private fun formatRest(seconds: Int): String {
    val safe = seconds.coerceAtLeast(0)
    return "${safe / 60}:${(safe % 60).toString().padStart(2, '0')}"
}
