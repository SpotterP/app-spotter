# LOG

Registre d'ús d'eines d'IA en les pantalles d'entrenaments en grup de l'app Flutter (`app-spotter`).

## Eines utilitzades
- **Google Gemini** (Model Gemini Helio)
- **GitHub Copilot** (autocompletat a VS Code)

## Consultes i adaptacions al codi

### 1. Parseig de `Group` amb camps poblats i no poblats (`group.dart`)
**Prompt:** `"fromJson en dart quan un camp del json pot venir com llista de strings (ids) o com llista de maps amb dades d'usuari"`

L'endpoint de llista (`GET /users/me/groups`) retorna `members` i `workout` com a simples IDs, mentre que el detall (`GET /users/me/groups/:groupId`) els retorna poblats com a objectes JSON, de manera que mapejar directament a `Friend.fromJson` o `GroupWorkout.fromJson` fallava en carregar la llista. A `lib/models/group.dart` es va resoldre filtrant amb `.whereType<Map<String, dynamic>>()` dins de `_people`, desant la mida real de l'array a `membersCount`, comprovant `json['workout'] is Map<String, dynamic>` i posant `'Ejercicio no disponible'` quan `exercise` arriba `null`.

### 2. Creació de grup amb data i rutina opcionals (`groups_screen.dart` i `group_service.dart`)
**Prompt:** `"showDatePicker opcional i DropdownButton amb valor null per defecte a flutter per triar una rutina al crear un grup"`

Es va adaptar a `lib/screens/groups_screen.dart` i `lib/services/group_service.dart`, fent les crides amb `auth.authorizedRequest` (igual que a `friend_service.dart`) i enviant la data amb `date.toUtc().toIso8601String()`. En provar la pantalla es va afegir un missatge d'error quan es prem "Crear" amb el nom buit, el prefix `'Rutina del grupo: ...'` a cada `DropdownMenuItem` perquè es vegi a què correspon el camp un cop triada una rutina, i la targeta d'accés a Grups al costat d'Amics a `lib/widgets/profile_shortcuts.dart` i `lib/screens/profile_screen.dart`.

### 3. Xat amb Socket.IO i refresc manual (`socket_service.dart` i `group_screen.dart`)
**Prompt:** `"escoltar events nous a socket_io_client en flutter i tancar la connexio al sortir de la pantalla"`

A `lib/services/socket_service.dart` s'han afegit `connectGroupChat` (`group:message`) i `connectGroupInvitations` (`group:invitation`) reutilitzant l'autenticació amb token dinàmic que ja tenia el servei i cridant `disconnect()` al `dispose()` de cada pantalla. A `lib/screens/group_screen.dart`, `_addMessage` comprova `m.id == message.id` per no duplicar el missatge enviat, i el botó d'actualitzar (`Icons.refresh`) crida tant `_load()` com `_loadStats()` perquè es refresquin també les gràfiques quan el proxy local de proves no deixa passar WebSockets.

### 4. Gràfiques de volum i confirmació d'esborrat (`group_screen.dart`)
**Prompt:** `"barres horitzontals amb FractionallySizedBox i SegmentedButton per canviar entre 7 i 30 dies a flutter"`

Per a les gràfiques de músculs i membres a `lib/screens/group_screen.dart` s'ha fet servir `SegmentedButton<int>` (`7` i `30` dies) i `FractionallySizedBox`, calculant el màxim amb `fold<double>(1, ...)` i `.clamp(0.0, 1.0)` per evitar `NaN` quan tots els membres tenen volum `0`. Per esborrar el grup (visible només per al propietari) es demana confirmació amb `showDialog<bool>` i `AlertDialog` i es comprova `mounted` abans de tancar la pantalla.
