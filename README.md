# Ivania Mobile 1.0 (Android)

Asistente personal por voz para Android (OnePlus) creada para Ivan (IIA Services).

## Funciones reales incluidas
- **Voz manos libres en español:** micrófono real (`speech_to_text`) + respuestas habladas (`flutter_tts`).
- **Cerebro NVIDIA NIM con herramientas reales:** compatible con modelos rápidos (`meta/llama-3.3-70b-instruct`) y de razonamiento profundo (`deepseek-ai/deepseek-r1`), usando tu propia clave `nvapi-...` guardada de forma cifrada en el teléfono.
- **Memoria permanente y tareas/pendientes:** recuerda tus datos, proyectos y tareas entre reinicios.
- **Internet y clima en vivo:** búsqueda web (DuckDuckGo + Wikipedia) y clima actual (`wttr.in`).
- **Acciones reales del teléfono:** llamadas (`tel:`), WhatsApp (`wa.me`), Google Maps, YouTube/navegador y copiar al portapapeles.

## Compilación automática en GitHub Actions (sin instalar Flutter en Windows)
1. Sube esta carpeta a un repositorio privado en GitHub (por ejemplo `ivania-mobile`).
2. Entra a la pestaña **Actions** en GitHub.
3. Descarga el artefacto `ivania-mobile-apk` (`app-release.apk`) e instálalo en tu OnePlus.
4. Al abrir Ivania, entra a **Ajustes** (arriba a la derecha), pega tu clave `nvapi-...` de NVIDIA y dale a **Guardar y Probar**.
