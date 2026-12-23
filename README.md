# Minim 2 - App

Ejercicio: implementar tests end-to-end y tests de contrato, e integrar su ejecución en las pipelines de CI/CD.

## Qué ya estaba hecho

- Los tests de la app con `flutter test`, incluido el recorrido de Marta (`test/app_flow_test.dart`), pero con una API simulada.
- El CI, que ejecuta el análisis del código y los tests.

## Qué he implementado

- **Tests end-to-end con el backend real**: el recorrido de Marta ahora funciona contra el backend de verdad. Entra, hace la rutina Pierna, la guarda y la ve en Progreso. También se prueban la barra de abajo y la contraseña incorrecta.
- **Arranque del backend** (`e2e/backend.js`): lo arranca con un MongoDB en memoria y datos de ejemplo.
- **CI/CD**: un job nuevo descarga el backend, lo arranca y ejecuta estos tests.

Los tests de contrato están en el [backend](https://github.com/SpotterP/backend-spotter/tree/minim2_moha).

## Prompts IA

- [IA_LOG.md](IA_LOG.md)
