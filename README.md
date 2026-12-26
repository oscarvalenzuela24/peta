# Peta

App de iOS para rutina, entrenos y peso. iOS 26, SwiftUI, sin dependencias.

El CI (`.github/workflows/build.yml`) pasa los tests y deja una `.ipa` sin firmar; se firma con AltStore, SideStore o Sideloadly.

## Báscula (experimental)

Para una Huawei Scale 3 por Bluetooth hacen falta las claves CAK, C1 y C2 (no se incluyen) y la MAC de la báscula. El protocolo está adaptado de [openScale](https://github.com/oliexdev/openScale).

## Licencia

GPL-3.0-or-later (ver `LICENSE`), porque incluye código adaptado de openScale.
