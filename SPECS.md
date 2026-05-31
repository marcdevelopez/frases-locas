# SPECS MVP v1.1 - Frases Locas

Version: 1.1 (cerrada con decisiones de producto y correcciones de coherencia)
Fecha: 2026-05-31
Plataforma objetivo MVP: Android (Flutter)
Expansion posterior: iOS (misma base Flutter)
Idioma inicial: Espanol

## 1) Vision del producto

Frases Locas es un juego linguistico donde la persona usuaria arma una tanda de frases con estructura fija y la app mezcla los elementos aleatoriamente para generar resultados correctos y naturales, sin usar IA generativa.

Estructura base objetivo:
Nombre + verbo + nombre + adverbio + lugar

Ejemplo:
Marcos abraza a Raquel suavemente en el parque.

## 2) Decisiones cerradas

1. Cada frase usa 2 nombres (alguien hace algo con/a alguien).
2. Los verbos se ingresan libremente por el usuario.
3. No se repiten verbos dentro de una tanda.
4. El tono lo define el azar por mezcla de entradas, manteniendo estructura fija.
5. No hay filtro de palabras ofensivas (uso personal).
6. La cantidad de frases N es configurable y visible en la pantalla de juego.
7. Se guarda historico de frases resultantes.
8. Salida principal en texto + opcion de voz (TTS) para realismo.
9. Lanzamiento inicial solo en espanol.
10. Arquitectura elegida: Riverpod.
11. API externa opcional solo si puede mantenerse gratis (sin obligar al producto).
12. Es optimo consultar web/API para clasificar verbo/adverbio cuando mejore calidad.
13. Se agrega entrada por voz opcional (STT) para cargar datos.
14. Se agregan 2 modos de reproduccion: voz del sistema (TTS) y voz grabada del usuario.
15. Clonado/sintesis con voz del usuario queda fuera del MVP.
16. La experiencia principal debe ser simple: una frase por pantalla y avance manual con boton Siguiente.
17. La formacion correcta de frase se decide con base linguistica local y API/web solo como ultima instancia.
18. Durante generacion y salida no se muestran dudas ni preguntas al usuario: la app decide automaticamente.
19. No se repite ningun token exacto en toda la tanda, incluyendo cruces entre categorias, tras normalizacion.
20. En captura por voz no hay prompts bloqueantes: la transcripcion entra como borrador editable si la confianza es baja.

## 3) Regla central de la tanda (MVP)

El usuario elige N frases y la app exige estas cantidades para ejecutar una tanda:
- N verbos
- 2N nombres
- N adverbios
- N lugares

Reglas de uso por tanda:
- Cada verbo se usa exactamente una vez.
- Cada adverbio se usa exactamente una vez.
- Cada lugar se usa exactamente una vez.
- Cada nombre se usa exactamente una vez (emparejado en pares).
- No hay repeticiones dentro de la misma tanda.
- No hay colisiones de token entre categorias dentro de la misma tanda (ejemplo: mismo texto en nombre y lugar).
- Excepcion: conectores y articulos generados por el motor (a, de, en, el, la, los, las, al, del).

Con esto, la app garantiza que no queden verbos sin usar en la tanda.

## 4) Alcance MVP (incluye)

- Juego de generacion por tandas con estructura fija.
- Configuracion de N en pantalla principal de juego (editable en cualquier momento).
- Entrada manual o por voz de nombres, verbos, adverbios y lugares.
- Motor gramatical por reglas (sin IA generativa).
- Presentacion secuencial: mostrar una sola frase por vez.
- Navegacion manual por usuario con boton Siguiente (sin avance automatico).
- Modo offline como base.
- Modo API opcional para clasificacion/correccion linguistica.
- Historial local de ejecuciones.
- Copiar y compartir resultados en texto.
- Lectura en voz de frases con TTS de Android.
- Grabacion y reproduccion de frases con voz del usuario.

## 5) Fuera de alcance MVP (por ahora)

- Login/cuentas.
- Juego online multijugador.
- Backend obligatorio.
- Moderacion avanzada de contenido.
- Soporte multi-idioma.

## 6) Requisitos funcionales

### FR-01 Configuracion dinamica de N
- Debe existir un control visible de cantidad de frases (N) en la pantalla de juego.
- El usuario puede cambiar N antes de generar una tanda nueva.
- Al cambiar N, la UI actualiza inmediatamente los contadores requeridos (N, 2N, N, N).
- No hay limite de negocio de N; en MVP se ejecuta por bloques tecnicos de hasta 500 frases por corrida para mantener estabilidad.

### FR-02 Entrada de datos por categoria
- Nombres: lista de 2N elementos.
- Verbos: lista de N elementos.
- Adverbios: lista de N elementos.
- Lugares: lista de N elementos.
- Cada item puede ingresarse por teclado o por dictado de voz.
- No se permite ejecutar si faltan elementos, hay duplicados en una categoria o colisiones entre categorias tras normalizacion.
- Normalizacion obligatoria para detectar duplicados: trim, minusculas, colapso de espacios y sin tildes.

### FR-03 Verbos libres con metadatos minimos
Para cada verbo ingresado por usuario se guarda:
- infinitivo (texto libre)
- forma conjugada 3a persona singular en presente (editable)
- clase verbal (transitivo, intransitivo, reciproco, pronominal, copulativo, desconocido)
- enlace hacia segundo nombre (a, con, sin, para, de, vacio, otro)
- sourceDecision (local_db, local_rule, api, manual)

Comportamiento:
- La app intenta proponer conjugacion por regla regular.
- La app intenta decidir clase verbal y enlace con base linguistica local.
- Si no hay certeza suficiente, usa API/web opcional para sugerir decision.
- Si aun hay duda, aplica regla interna de desempate y continua sin preguntar.
- El usuario puede corregir manualmente la conjugacion si no suena bien.

### FR-04 Adverbios con tipo opcional
Para cada adverbio:
- texto del adverbio
- tipo opcional (modo, tiempo, frecuencia, cantidad, afirmacion, negacion)
- sourceDecision (local_db, local_rule, api, manual)

El tipo ayuda a evitar combinaciones raras segun la plantilla.

Si el tipo no puede determinarse con certeza, se aplica tipo por defecto segun reglas internas y se continua sin interrumpir el flujo.

### FR-05 Generador de frases
Para una tanda de N frases:
1. Valida cantidades exactas requeridas.
2. Mezcla aleatoriamente cada lista con semilla.
3. Resuelve decision gramatical por verbo/adverbio con jerarquia local-first.
4. Toma por indice i:
   - N1 y N2 desde nombres mezclados (pares consecutivos)
   - V desde verbos mezclados
   - ADV desde adverbios mezclados
   - PLACE desde lugares mezclados
5. Selecciona plantilla correcta segun clase verbal y enlace.
6. Renderiza la frase con plantilla base.
7. Aplica postproceso gramatical: limpieza de espacios, mayuscula inicial, punto final y contracciones obligatorias.
8. Si hay empate entre opciones validas, aplica desempate deterministico (prioridad de plantilla y orden por semilla) sin preguntar.

Plantilla base MVP:
{N1} {V3S} {LINK} {N2} {ADV} en {PLACE}.

Notas:
- {LINK} sale del metadato del verbo (a, con, sin, para, de, vacio, otro).
- Si LINK es vacio, se omite sin dejar doble espacio.
- Contracciones obligatorias: "a el" -> "al" y "de el" -> "del".
- El campo lugar puede venir con articulo incluido (ej. "el parque") o sin articulo (ej. "casa").
- Si lugar viene sin articulo y existe coincidencia en base local, el motor inyecta articulo recomendado sin preguntar.

### FR-06 No repeticion global intra-tanda
- Ningun verbo se repite.
- Ningun adverbio se repite.
- Ningun lugar se repite.
- Ningun nombre se repite.
- Ningun token normalizado puede repetirse entre categorias de entrada en la misma tanda.
- Se excluyen de esta regla los tokens funcionales que agrega el motor (articulos, preposiciones y contracciones).

### FR-07 Historial local
Guardar por ejecucion:
- fecha/hora
- N
- semilla
- snapshot de entradas
- frases generadas

### FR-08 Salida secuencial y comparticion
- Mostrar una sola frase activa por pantalla.
- Mostrar indicador de progreso: frase actual i/N.
- Boton Siguiente para pasar a la siguiente frase cuando el usuario lo decida.
- Sin avance automatico entre frases.
- Al finalizar la tanda, mostrar resumen final con opcion de copiar/compartir todo el texto.

### FR-09 Entrada por voz (STT)
- Boton de microfono en cada categoria (nombre, verbo, adverbio, lugar).
- Reconocimiento en espanol para dictar un item por vez.
- La transcripcion siempre queda editable antes de guardar.
- Si la confianza es baja, se guarda como borrador marcado para revisar sin popup bloqueante ni preguntas.

### FR-10 Lectura en voz del sistema (TTS)
- Boton para leer la frase actual.
- Uso de motor TTS nativo de Android.
- Seleccion de voz espanola disponible con mejor calidad detectada.
- Si no hay voz de alta calidad instalada, mostrar guia breve para instalarla en sistema.
- La lectura se activa solo por accion del usuario (sin autolectura por defecto).

### FR-11 Reproduccion con voz del usuario (grabacion)
- Permitir grabar audio del usuario para la frase actual.
- Permitir reproducir, borrar y volver a grabar.
- La reproduccion en voz del usuario se basa en audio grabado, no en sintesis de voz clonada.
- Debe funcionar offline una vez guardada la grabacion.

### FR-12 Modo API linguistica opcional
La app funciona sin red. Adicionalmente, puede activar un modo opcional para mejorar decision de formacion de frase:
- Clasificar verbo/adverbio automaticamente.
- Sugerir clase verbal y enlace/preposicion correcta.
- Validar naturalidad basica de la frase final.

Reglas de este modo:
- Nunca bloquea la generacion.
- Si API falla o no responde, se continua con motor offline.
- Todas las respuestas de API se cachean localmente.
- La API se consulta solo cuando la base local/reglas no alcanzan.
- No se muestran preguntas al usuario por incertidumbre de clasificacion.
- Timeouts estrictos: 1200 ms por request.
- Reintentos: maximo 1 reintento con backoff de 300 ms.
- Limite local de uso: maximo 10 requests/minuto por dispositivo.
- Circuit breaker: al detectar 3 fallos consecutivos, desactivar API por 10 minutos y seguir en offline.

### FR-13 Jerarquia de decision gramatical (obligatoria)
Orden de decision para formar frases correctas:
1. Base linguistica local (preferente).
2. Reglas locales deterministicas.
3. API/web opcional (ultima instancia automatica).
4. Desempate automatico interno si persiste ambiguedad.

La app debe registrar para cada verbo/adverbio el origen de la decision usada.

### FR-14 Salida limpia sin preguntas
- Durante generacion y reproduccion de frases no se muestran prompts de duda linguistica.
- La salida debe ser directa: frase lista para leer/oir y boton Siguiente.
- Cualquier ajuste linguistico se resuelve internamente sin interrumpir la experiencia.
- Cualquier confirmacion de STT aplica solo en fase de captura de datos, no en la fase de salida.

### FR-15 Postproceso gramatical de superficie (obligatorio)
- Aplicar contracciones "a el" -> "al" y "de el" -> "del".
- Evitar repeticion de preposiciones contiguas (ejemplo: "en en").
- Eliminar dobles espacios y signos de puntuacion invalidos.
- Mantener primera letra en mayuscula y cierre con punto final.

## 7) Requisitos no funcionales

### NFR-01 Offline first
- El flujo completo debe operar sin internet.

### NFR-02 Rendimiento
- Complejidad O(N).
- Objetivo: generar 500 frases en menos de 2 segundos en dispositivo medio (sin TTS y sin API).
- Para N > 500, procesar por bloques de 500 sin congelar UI.

### NFR-03 Confiabilidad
- Sin cierres inesperados por entradas invalidas.
- Mensajes de error claros para completar cantidades requeridas.

### NFR-04 Mantenibilidad
- Arquitectura por capas desacoplada.
- Reglas gramaticales aisladas del UI.

### NFR-05 Testabilidad
- Pruebas unitarias de conjugacion, mezcla y render.
- Pruebas de integracion de flujo completo.

### NFR-06 Cobertura linguistica minima
- La base local debe incluir un catalogo inicial suficiente para decisiones comunes de formacion.
- Objetivo MVP: al menos 300 verbos frecuentes con clase verbal y enlace recomendado.
- Objetivo MVP: al menos 150 adverbios clasificados por tipo.

## 8) Diseno linguistico sin IA generativa

## 8.1 Modelo de datos

Entidad VerbEntry:
- id
- infinitive
- present3s
- verbClass
- linkToSecondName
- source (manual, auto_rule, api)

Entidad AdverbEntry:
- id
- text
- adverbType (opcional)
- source (manual, api)

Entidad GrammarDecisionTrace:
- id
- batchId
- tokenType (verb, adverb)
- tokenValue
- decision (verbClass, link, adverbType)
- decisionSource (local_db, local_rule, api, manual)
- createdAt

Entidad PlaceEntry:
- id
- text
- normalizedText
- articleHint (none, el, la, los, las, unknown)

Entidad GameBatch:
- n
- names[]
- verbs[]
- adverbs[]
- places[]
- seed

Entidad GenerationHistory:
- id
- createdAt
- n
- seed
- inputSnapshot
- phrases[]

Entidad VoiceClip:
- id
- historyId
- phraseIndex
- filePath
- durationMs
- createdAt
- source (user_recording)

## 8.2 Algoritmo de conjugacion base

- Reglas regulares iniciales:
  - -ar -> -a (cantar -> canta)
  - -er -> -e (comer -> come)
  - -ir -> -e (vivir -> vive)
- Siempre editable por usuario para cubrir irregulares.
- No depende de IA ni base masiva para funcionar.

## 8.3 Algoritmo de generacion (detallado)

1. Recibir N.
2. Validar que hay 2N nombres, N verbos, N adverbios y N lugares.
3. Validar unicidad por categoria y no colision entre categorias tras normalizacion.
4. Resolver metadatos de cada verbo/adverbio con jerarquia: local_db -> local_rule -> api -> auto_fallback.
5. Dividir en bloques de 500 si N supera ese tamano.
6. Sembrar random.
7. Mezclar cada lista.
8. Para i en 0..N-1:
   - n1 = names[2i]
   - n2 = names[2i+1]
   - v = verbs[i]
   - adv = adverbs[i]
   - p = places[i]
  - plantilla = chooseTemplate(v.verbClass, v.linkToSecondName)
  - frase = render(plantilla, n1, v.present3s, v.linkToSecondName, n2, adv.text, p.text)
  - frase = postprocessGrammar(frase, p.articleHint)
9. Guardar historial y trazas de decision.
10. Mostrar resultado y acciones.

## 9) APIs/web recomendadas (opcionales y gratis)

Estas integraciones son opcionales y no bloqueantes.

### Opcion A: Wikcionario (MediaWiki API)
Uso sugerido:
- Consultar entrada lexical para inferir si una palabra es verbo/adverbio.
- Extraer pistas de regimen y uso para decidir enlace/preposicion.
- Sin costo directo, sin key obligatoria.
- Riesgo: respuesta no siempre estructurada uniforme.
- Criterio de uso en app: solo consultas puntuales de clasificacion cuando local_db y local_rule no resuelven.

### Opcion B: LanguageTool public API
Uso sugerido:
- Revisar frases finales para detectar errores basicos de gramatica/ortografia.
- Tiene endpoint publico gratuito con limites y sin SLA.
- Riesgo: limites de uso y cambios de disponibilidad.
- Criterio de uso en app: chequeo rapido de frase final solo en modo API y con timeout de 1200 ms.

### Opcion C: Fallback automatico local
Uso sugerido:
- Si A o B no responden, aplicar reglas locales de respaldo.
- Garantiza continuidad 100% offline y sin preguntas al usuario.

Decision de producto:
- MVP no depende de ninguna API.
- API solo mejora calidad cuando esta disponible gratis.
- API/web se consulta solo en ultima instancia cuando local_db y reglas no alcanzan.
- Si se exceden limites o hay errores repetidos, se auto-desactiva temporalmente sin interrumpir la tanda.

## 10) Arquitectura tecnica Flutter

Stack:
- Flutter + Dart
- Riverpod para estado
- Isar para persistencia local
- flutter_tts para voz
- speech_to_text para dictado
- record + just_audio para grabacion y reproduccion
- dio o http para llamadas API opcionales

Capas:
- presentation/
- domain/
- data/
- core/

Casos de uso:
- UpdatePhraseCountUseCase
- ValidateBatchInputsUseCase
- SuggestVerbMetadataUseCase
- SuggestAdverbTypeUseCase
- GenerateBatchUseCase
- SaveHistoryUseCase
- DictateInputUseCase
- PlaySystemTtsUseCase
- SaveVoiceClipUseCase
- PlayVoiceClipUseCase

## 11) UX MVP

### Pantalla Juego
- Selector visible de N.
- Indicadores de progreso de entradas:
  - Nombres: x/2N
  - Verbos: x/N
  - Adverbios: x/N
  - Lugares: x/N
- Boton generar (habilitado solo cuando cumple cantidades y unicidad).

### Pantalla Entradas
- Alta/edicion por categoria.
- Boton de microfono por campo para dictado rapido.
- En verbos:
  - input infinitivo
  - propuesta auto de conjugacion
  - selector de enlace (a, con, sin, para, de, vacio, otro)
- En adverbios:
  - input texto
  - tipo opcional
- Deteccion automatica de tipo (API opcional) con fallback local silencioso.

### Pantalla Resultado
- Tarjeta unica con la frase actual.
- Indicador visual de progreso (ej. 3/20).
- Selector de modo de voz: sistema o usuario.
- Leer en voz (sistema) solo bajo pulsacion.
- Grabar/reproducir en voz del usuario para la frase actual.
- Boton Siguiente para avanzar manualmente.
- Sin cambio de frase automatico.
- Al terminar, vista resumen con copiar/compartir texto completo.
- Guardar en historial.

### Pantalla Historial
- Lista de tandas previas.
- Detalle de frases y relectura por voz.

## 12) Validaciones

Nombre:
- 2..30 caracteres
- letras, espacios y guion

Verbo:
- infinitivo: 2..40 caracteres
- present3s obligatorio antes de generar
- enlace obligatorio (puede ser vacio)

Adverbio:
- 2..40 caracteres

Lugar:
- 2..60 caracteres

Reglas de tanda:
- cantidades exactas requeridas
- sin duplicados por categoria ni colisiones entre categorias tras normalizacion

Regla operacional de N:
- soporte en una corrida: N >= 1
- para N > 500 se ejecuta en bloques internos de 500

Reglas de voz:
- permiso de microfono obligatorio para dictado y grabacion
- transcripcion por voz siempre confirmable/editable
- sin prompts bloqueantes por baja confianza; usar borrador editable marcado
- duracion maxima sugerida por clip: 20s

Reglas de espontaneidad:
- no mostrar preguntas de desambiguacion durante la tanda
- resolver ambiguedades por reglas internas

## 13) Testing

Unit tests:
- conjugacion regular
- decision de clase verbal y enlace desde local_db
- fallback local_rule cuando no hay entrada en base
- render de plantilla con y sin enlace
- desempate deterministico sin interaccion
- validacion de cantidades exactas
- validacion de unicidad
- validacion de no colision entre categorias tras normalizacion
- reproducibilidad por semilla
- contracciones "a el" -> "al" y "de el" -> "del"
- postproceso de limpieza de dobles preposiciones y espacios

Integration tests:
- flujo completo crear entradas -> generar -> guardar historial
- flujo con verbo desconocido: consulta API opcional y fallback automatico local
- avance de frases una por una con boton Siguiente
- sin avance automatico de frase
- sin prompts de duda durante generacion/salida
- dictado STT a campo editable
- lectura TTS invocable
- grabar y reproducir clip de voz del usuario
- fallback cuando API falla
- N > 500 procesado por bloques sin bloqueo de UI
- STT con confianza baja genera borrador editable sin popup de confirmacion

QA manual:
- 1000 frases generadas con sets variados
- revision humana de naturalidad
- objetivo aceptable >= 95%

## 14) Seguridad y privacidad

- Sin cuenta ni datos sensibles.
- Todo se guarda localmente.
- API opcional solo bajo activacion explicita del usuario.
- Sin envio automatico de historial salvo consentimiento.
- Grabaciones de voz del usuario guardadas localmente con opcion de borrado.
- No se implementa clonacion/sintesis de voz del usuario en MVP.

## 15) Roadmap sugerido

Fase A (Android MVP):
- Semana 1: dominio, validadores, generador, historial
- Semana 2: UI de juego + entradas + resultado
- Semana 3: STT + TTS + grabacion voz usuario + modo API opcional + cache
- Semana 4: pruebas, pulido y release interna

Fase B (iOS):
- Ajustes de permisos, TTS y QA en iOS
- Reuso alto del codigo de dominio y data

## 16) Riesgos y mitigaciones

Riesgo: conjugaciones raras en verbos irregulares ingresados libremente.
Mitigacion: present3s editable y sugerencia via API opcional.

Riesgo: APIs gratis inestables o limitadas.
Mitigacion: arquitectura offline-first y fallback automatico local.

Riesgo: frases poco naturales por entradas extremas.
Mitigacion: clasificacion de adverbio y validaciones adicionales de estilo basico.

Riesgo: cobertura insuficiente en base local para decidir formacion correcta.
Mitigacion: ampliar catalogo lexical y activar API opcional como ultima instancia.

Riesgo: desambiguacion automatica ocasionalmente suboptima.
Mitigacion: ranking de plantillas, desempate deterministico y mejora incremental de base local.

Riesgo: baja precision de dictado en nombres o palabras raras.
Mitigacion: guardado como borrador editable, marcador visual de baja confianza y edicion rapida sin bloquear flujo.

Riesgo: confusion entre "voz del usuario" y "voz clonada".
Mitigacion: especificar en UI que MVP solo reproduce audio grabado por el usuario.

## 17) Criterio de aceptacion global MVP

MVP listo cuando:
- genera tandas completas con estructura fija y sin repeticion
- no repite tokens entre categorias tras normalizacion (salvo tokens funcionales del motor)
- usa todos los verbos de la tanda exactamente una vez
- permite cambiar N facilmente desde pantalla de juego
- funciona offline sin bloquearse
- guarda historial local
- muestra frases de una en una
- permite avanzar solo cuando usuario pulsa Siguiente
- comparte texto al finalizar la tanda
- permite entrada por voz en los campos
- lee frases con TTS del sistema
- reproduce frases grabadas con voz del usuario
- decide formacion gramatical con jerarquia local_db -> local_rule -> api -> auto_fallback
- no muestra dudas ni preguntas al usuario durante generacion/salida
- aplica contracciones y limpieza gramatical de superficie automaticamente
- si N > 500 mantiene estabilidad procesando en bloques
- mantiene modo API opcional como mejora, no como dependencia
