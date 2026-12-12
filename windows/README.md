# Windows — 1 Solo análisis no instala nada se puede ejecutar incluso fuera de Alpine

Versión Windows de este repo.

- Sin binario Windows previo detectado: usa el lanzador genérico.

Uso:

```powershell
 powershell -ExecutionPolicy Bypass -File windows\alpine-autoinst-c20.ps1 --list
 windows\alpine-autoinst-c20.cmd
```

El lanzador detecta .exe publicado, proyecto .NET, lanzador PowerShell/CMD de la raíz, Python, Java o shell vía WSL (ver PLATAFORMAS.md).
