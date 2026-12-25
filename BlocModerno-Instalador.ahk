#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
;@Ahk2Exe-SetName Instalador de Bloc Moderno
;@Ahk2Exe-SetDescription Instalador de Bloc Moderno
;@Ahk2Exe-SetCompanyName EsqueletonBX
;@Ahk2Exe-SetCopyright © 2026 EsqueletonBX
;@Ahk2Exe-SetVersion 1.8.0
;@Ahk2Exe-SetMainIcon BlocModerno.ico
; ══════════════════════════════════════════════════════════════════════
;  INSTALADOR DE BLOC MODERNO  ·  AutoHotkey v2.0.35
;
;  Para generarlo:
;   1. Compilá BlocModerno.ahk  →  BlocModerno.exe
;   2. Dejá en la misma carpeta: Instalador.ahk, BlocModerno.exe y BlocModerno.ico
;   3. Compilá Instalador.ahk   →  BlocModerno-Instalador.exe  (es el único archivo que se comparte)
;
;  Instala solo para el usuario actual, así que no pide permisos de administrador.
;  Parámetros:  /silencioso   instala o actualiza sin mostrar nada
;               /abrir        con /silencioso, abre el programa al terminar
;               /desinstalar  desinstala  (con /silencioso, sin preguntar)
; ══════════════════════════════════════════════════════════════════════

; ── Datos del programa: para otra app alcanza con cambiar esto y el FileInstall de Copia() ──
global APP := "Bloc Moderno"
global VERSION := "1.8.0"                  ; subila en cada versión nueva, igual que arriba
global EDITOR := "EsqueletonBX"
global CLAVE := "BlocModerno"         ; nombre interno: no lo cambies entre versiones
global EXE := "BlocModerno.exe"
global DATOS := A_AppData "\BlocModerno"   ; ajustes y borradores

global CARPETA := EnvGet("LOCALAPPDATA") "\Programs\" APP
global REG_APP := "HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\" CLAVE
global REG_INICIO := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
global ACCESO_MENU := A_Programs "\" APP ".lnk", ACCESO_ESCR := A_Desktop "\" APP ".lnk"

; el instalador sale en el idioma de Windows: español si Windows está en español, si no en inglés
global INGLES := (DllCall("GetUserDefaultUILanguage", "ushort") & 0x3FF) != 0x0A
Tx(es, en) => INGLES ? en : es
global DIRICO := CARPETA "\iconos"        ; uno por tipo de archivo, los dibuja la clase Iconos
global CLASES := "HKCU\Software\Classes\", PROG := "BlocModerno.Texto", CAP := "Software\BlocModerno\Capabilities"

silencioso := false, abrir := false, quitar := A_ScriptName = "Desinstalar.exe"
for a in A_Args {
    if (a = "/silencioso")
        silencioso := true
    else if (a = "/abrir")
        abrir := true
    else if (a = "/desinstalar")
        quitar := true
}
if silencioso {
    try {
        if quitar
            Desinstala(false)
        else
            Instala(FileExist(ACCESO_ESCR) != "")
        mal := 0
    } catch
        mal := 1
    if (abrir && !quitar && FileExist(CARPETA "\" EXE))      ; vuelve a abrir el programa después de actualizarlo solo
        try Run('"' CARPETA "\" EXE '"', CARPETA)
    ExitApp(mal)
}
Ventana.Abre(quitar)

; ══════════════════════════ INSTALAR ══════════════════════════════════
Instala(escritorio) {
    if !A_IsCompiled
        throw Error("Compilá Instalador.ahk antes de usarlo")
    DirCreate(CARPETA)
    CierraApp()
    QuitaAnterior()
    Copia(CARPETA "\" EXE)
    if (A_ScriptFullPath != CARPETA "\Desinstalar.exe")
        FileCopy(A_ScriptFullPath, CARPETA "\Desinstalar.exe", 1)      ; el mismo programa sirve para desinstalar
    Acceso(ACCESO_MENU)
    if escritorio
        Acceso(ACCESO_ESCR)
    else if FileExist(ACCESO_ESCR)
        FileDelete(ACCESO_ESCR)
    ; esto es lo que la hace aparecer en Configuración > Aplicaciones
    un := '"' CARPETA '\Desinstalar.exe" /desinstalar'
    for k, v in Map("DisplayName", APP, "DisplayVersion", VERSION, "Publisher", EDITOR, "DisplayIcon", CARPETA "\" EXE
        , "InstallLocation", CARPETA, "InstallDate", FormatTime(, "yyyyMMdd"), "UninstallString", un, "QuietUninstallString", un " /silencioso")
        RegWrite(v, "REG_SZ", REG_APP, k)
    kb := (FileGetSize(CARPETA "\" EXE) + FileGetSize(CARPETA "\Desinstalar.exe")) // 1024
    for k, v in Map("EstimatedSize", kb, "NoModify", 1, "NoRepair", 1)
        RegWrite(v, "REG_DWORD", REG_APP, k)
    Asocia()
    AvisaTipos()
}
; lo suma a «Abrir con» y a la lista de programas predeterminados. No cambia el predeterminado: eso lo elige cada uno
Asocia() {
    ab := '"' CARPETA "\" EXE '" "%1"', ic := CARPETA "\" EXE ",0", ok := Iconos.Hace(DIRICO)
    RegWrite(ab, "REG_SZ", CLASES "Applications\" EXE "\shell\open\command"), RegWrite(APP, "REG_SZ", CLASES "Applications\" EXE, "FriendlyAppName")
    RegWrite(ok ? DIRICO "\Texto.ico" : ic, "REG_SZ", CLASES "Applications\" EXE "\DefaultIcon")
    RegWrite(APP, "REG_SZ", "HKCU\" CAP, "ApplicationName"), RegWrite(Tx("Bloc de notas con pestañas", "Notepad with tabs"), "REG_SZ", "HKCU\" CAP, "ApplicationDescription"), RegWrite(ic, "REG_SZ", "HKCU\" CAP, "ApplicationIcon")
    for k, q in Iconos.tipos {                              ; cada tipo tiene su nombre y su ícono
        p := CLAVE "." k
        RegWrite(q[1], "REG_SZ", CLASES p), RegWrite(ok ? DIRICO "\" k ".ico" : ic, "REG_SZ", CLASES p "\DefaultIcon"), RegWrite(ab, "REG_SZ", CLASES p "\shell\open\command")
        for x in q[2] {
            if (p != PROG && RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\" x "\UserChoice", "ProgId", "") != PROG)
                try RegDelete(CLASES x "\OpenWithProgids", PROG)       ; hasta la 1.3.0 todos compartían el mismo
            RegWrite("", "REG_SZ", CLASES x "\OpenWithProgids", p), RegWrite(p, "REG_SZ", "HKCU\" CAP "\FileAssociations", x)
            RegWrite("", "REG_SZ", CLASES "Applications\" EXE "\SupportedTypes", x)
        }
    }
    RegWrite(CAP, "REG_SZ", "HKCU\Software\RegisteredApplications", APP)      ; para que figure en Aplicaciones predeterminadas
    if ok
        for k, q in Iconos.tipos
            for x in q[2]
                try IconoElegido(x, DIRICO "\" k ".ico")
}
; según cómo se haya elegido el programa, Windows puede usar una entrada propia (como «txt_auto_file»): si abre el bloc, lleva el mismo ícono
IconoElegido(x, ico) {
    fe := "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\" x
    for p in [RegRead(fe "\UserChoice", "ProgId", ""), RegRead(fe "\UserChoiceLatest\ProgId", "ProgId", ""), RegRead(CLASES x, , RegRead("HKCR\" x, , ""))]
        if (p != "" && InStr(p, CLAVE ".") != 1 && p != "Applications\" EXE && InStr(RegRead(CLASES p "\shell\open\command", , RegRead("HKCR\" p "\shell\open\command", , "")), "\" EXE))
            RegWrite(ico, "REG_SZ", CLASES p "\DefaultIcon")
}
QuitaElegido(x) {
    fe := "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\" x
    for p in [RegRead(fe "\UserChoice", "ProgId", ""), RegRead(fe "\UserChoiceLatest\ProgId", "ProgId", ""), RegRead(CLASES x, , RegRead("HKCR\" x, , ""))]
        if (p != "" && InStr(RegRead(CLASES p "\DefaultIcon", , ""), DIRICO "\") = 1)
            RegDeleteKey(CLASES p "\DefaultIcon")
}
Desasocia() {
    for k, q in Iconos.tipos {
        for x in q[2]
            QuitaElegido(x)
        for x in q[2]
            for p in [PROG, CLAVE "." k]
                try RegDelete(CLASES x "\OpenWithProgids", p)
        try RegDeleteKey(CLASES CLAVE "." k)
        try FileDelete(DIRICO "\" k ".ico")
    }
    for k in [CLASES "Applications\" EXE, "HKCU\Software\BlocModerno"]
        try RegDeleteKey(k)
    try RegDelete("HKCU\Software\RegisteredApplications", APP)
    try DirDelete(DIRICO)
}
; si el acceso directo ya está bien no lo toca: al rehacerlo, Windows lo desancla del menú Inicio
Acceso(lnk) {
    des := ""
    if FileExist(lnk)
        try FileGetShortcut(lnk, &des)
    if (des != CARPETA "\" EXE)
        FileCreateShortcut(CARPETA "\" EXE, lnk, CARPETA, , APP, CARPETA "\" EXE)
}
; si antes se instaló con otro nombre, saca lo viejo para que no quede duplicada
QuitaAnterior() {
    vieja := RTrim(RegRead(REG_APP, "InstallLocation", ""), "\")
    if (vieja = "" || vieja = CARPETA || !InStr(vieja, EnvGet("LOCALAPPDATA") "\Programs\"))
        return
    exeV := RegRead(REG_APP, "DisplayIcon", ""), nom := RegRead(REG_APP, "DisplayName", "")
    if (InStr(exeV, vieja "\") = 1)
        CierraApp(exeV)
    else
        exeV := ""
    for f in [exeV, vieja "\Desinstalar.exe", nom = "" ? "" : A_Programs "\" nom ".lnk", nom = "" ? "" : A_Desktop "\" nom ".lnk"]
        if (f != "" && f != A_ScriptFullPath)
            try FileDelete(f)
    try DirDelete(vieja)                                    ; solo si quedó vacía
    if InStr(RegRead(REG_INICIO, CLAVE, ""), vieja "\")
        RegWrite('"' CARPETA "\" EXE '"', "REG_SZ", REG_INICIO, CLAVE)
}
Copia(destino) {
    loop 10 {                                               ; el archivo puede tardar un instante en liberarse
        try {
            DirCreate(CARPETA)                              ; por si la estaba borrando una desinstalación reciente
            FileInstall("BlocModerno.exe", destino, 1)
            return
        } catch Error as e
            Sleep(200)
    }
    throw Error(Tx("No se pudo copiar el programa. Cerralo e intentá de nuevo", "Couldn't copy the program. Close it and try again"))
}

; ══════════════════════════ DESINSTALAR ═══════════════════════════════
Desinstala(borraDatos) {
    CierraApp()
    ; el inicio automático solo se quita si apunta a esta instalación
    if InStr(RegRead(REG_INICIO, CLAVE, ""), CARPETA)
        RegDelete(REG_INICIO, CLAVE)
    for f in [ACCESO_MENU, ACCESO_ESCR, CARPETA "\" EXE]
        if FileExist(f)
            loop 10 {
                try {
                    FileDelete(f)
                    break
                } catch
                    Sleep(200)
            }
    if FileExist(CARPETA "\" EXE)
        throw Error(Tx("No se pudo borrar el programa. Cerralo e intentá de nuevo", "Couldn't delete the program. Close it and try again"))
    if borraDatos
        for f in ["config.ini", "errores.txt"]
            try FileDelete(DATOS "\" f)
    if borraDatos
        loop files DATOS "\sesion*", "D" {                  ; solo los archivos que crea el programa
            for f in ["indice.txt", "b*.txt"]
                try FileDelete(A_LoopFileFullPath "\" f)
            try DirDelete(A_LoopFileFullPath)
        }
    if borraDatos
        loop files DATOS "\versiones\*", "D" {
            try FileDelete(A_LoopFileFullPath "\*.ver")
            try DirDelete(A_LoopFileFullPath)
        }
    if borraDatos
        try DirDelete(DATOS "\versiones")
    if borraDatos
        try DirDelete(DATOS)                                ; solo si quedó vacía
    Desasocia()
    try RegDeleteKey(REG_APP)
    AvisaTipos()
    OnExit(BorraResto)
}
BorraResto(*) {                                             ; un programa no puede borrarse a sí mismo: lo hace Windows al cerrarse
    if !FileExist(CARPETA "\Desinstalar.exe")
        return
    ; si en el medio se volvió a instalar, no toca nada
    orden := 'ping -n 3 127.0.0.1 >nul & if not exist "' CARPETA '\' EXE '" (del /q "' CARPETA '\Desinstalar.exe" & rmdir "' CARPETA '")'
    try Run(A_ComSpec ' /s /c "' orden '"', A_Temp, "Hide")
}

CierraApp(ruta := "") {
    DetectHiddenWindows(false)
    if (ruta = "")
        ruta := CARPETA "\" EXE
    for h in WinGetList("ahk_exe " ruta)
        try PostMessage(0x10, , , , h)                      ; cierre normal, así guarda los borradores
    DetectHiddenWindows(true)
    loop 25 {
        if !WinExist("ahk_exe " ruta)
            return
        Sleep(100)
    }
    for h in WinGetList("ahk_exe " ruta)
        try ProcessClose(WinGetPID(h))
    Sleep(300)
}
AvisaTipos() {                                              ; que el Explorador vuelva a leer los íconos ya mismo
    DllCall("shell32\SHChangeNotify", "int", 0x08000000, "uint", 0x1000, "ptr", 0, "ptr", 0)
}
AvisaMenu() => DllCall("shell32\SHChangeNotify", "int", 0x08000000, "uint", 0, "ptr", 0, "ptr", 0)

; ══════════════════════════ ÍCONOS DE LOS ARCHIVOS ════════════════════
; Una hoja blanca con un dibujo distinto por tipo. Se generan acá, así no hay que compilar con más archivos.
class Iconos {
    ; clave: [descripción que muestra el Explorador, extensiones, color, dibujo]  ·  grilla de 64×64
    ; P línea · C punto · R rectángulo · F rectángulo relleno · W línea blanca
    static tipos := Map(
        "Texto", [Tx("Documento de texto", "Text document"), [".txt"], 0x5F6B7A, "P 20 27 44 27|P 20 34 44 34|P 20 41 44 41|P 20 48 35 48"],
        "Registro", [Tx("Registro", "Log file"), [".log"], 0x5F6B7A, "C 21 28 2.4|P 28 28 44 28|C 21 38 2.4|P 28 38 44 38|C 21 48 2.4|P 28 48 40 48"],
        "Markdown", [Tx("Documento de Markdown", "Markdown document"), [".md", ".markdown"], 0x6B4FC8, "P 17 47 17 30 23.5 39 30 30 30 47|P 40 30 40 47|P 34.5 41.5 40 47 45.5 41.5"],
        "Config", [Tx("Archivo de configuración", "Configuration file"), [".ini", ".cfg", ".conf", ".yml", ".yaml", ".toml"], 0x0F7C86, "P 18 29 46 29|C 38 29 4|P 18 38.5 46 38.5|C 26 38.5 4|P 18 48 46 48|C 40 48 4"],
        "Tabla", [Tx("Tabla CSV", "CSV table"), [".csv"], 0x18824A, "R 18 27 28 22 2|P 18 34.5 46 34.5|P 18 41.8 46 41.8|P 28 27 28 49"],
        "Json", [Tx("Archivo JSON", "JSON file"), [".json"], 0xB87400, "P 28 27 25 27.6 24 30 24 34 23 36.6 20 38 23 39.4 24 42 24 46 25 48.4 28 49|P 36 27 39 27.6 40 30 40 34 41 36.6 44 38 41 39.4 40 42 40 46 39 48.4 36 49"],
        "Web", [Tx("Página o datos con etiquetas", "Tagged page or data"), [".html", ".htm", ".xml"], 0xD4511E, "P 25 30 17 38 25 46|P 39 30 47 38 39 46|P 35 27 29 49"],
        "Css", [Tx("Hoja de estilos", "Style sheet"), [".css"], 0x1F6FD0, "P 28.5 27 25 49|P 39.5 27 36 49|P 20.5 34 45 34|P 19 42 43.5 42"],
        "Js", [Tx("Código JavaScript", "JavaScript code"), [".js"], 0xE0A800, "F 17 24 30 28 5|W 28 31 28 42 26.6 44.8 24 45.2 22 43.4|W 41.5 33 39.5 31 36 31 34.6 33.6 36 36.8 39.6 38.6 41.4 41.2 40.4 44.4 37 45.4 34 43.4"],
        "Ahk", [Tx("Código de AutoHotkey", "AutoHotkey code"), [".ahk"], 0x2E9E4F, "F 17 24 30 28 7|W 25.5 45.5 32 30.5 38.5 45.5|W 28 40.6 36 40.6"],
        "Consola", [Tx("Código para la consola", "Console script"), [".bat", ".cmd", ".ps1"], 0x30353D, "F 16 25 32 26 5|W 22.5 32 28.5 38 22.5 44|W 32 44.5 41 44.5"],
        "Subtitulos", [Tx("Subtítulos", "Subtitles"), [".srt"], 0xC23A7A, "R 16 27 32 22 5|P 22 37 30 37|P 35 37 42 37|P 22 43 27 43|P 32 43 42 43"])
    static tams := [16, 20, 24, 32, 40, 48, 64, 96, 256], g := 0

    static Hace(dir) {                                      ; true si quedaron todos
        DllCall("LoadLibrary", "str", "gdiplus"), si := Buffer(24, 0), NumPut("uint", 1, si)
        if DllCall("gdiplus\GdiplusStartup", "ptr*", &tok := 0, "ptr", si, "ptr", 0)
            return false
        try {
            DirCreate(dir)
            for k, q in this.tipos
                this.Archivo(dir "\" k ".ico", q[3], q[4])
            return true
        }
        return false
    }
    static Archivo(ruta, col, dib) {                        ; junta todos los tamaños en un .ico
        n := this.tams.Length, partes := [], tot := 6 + n * 16, tmp := A_Temp "\bmico" A_TickCount ".png"
        for t in this.tams {
            this.Dibuja(t, col, dib, tmp), b := FileRead(tmp, "RAW"), partes.Push(b), tot += b.Size
        }
        try FileDelete(tmp)
        o := Buffer(tot, 0), NumPut("ushort", 0, "ushort", 1, "ushort", n, o), pos := 6 + n * 16
        for b in partes {
            e := 6 + (A_Index - 1) * 16, t := this.tams[A_Index] & 255
            NumPut("uchar", t, "uchar", t, "uchar", 0, "uchar", 0, "ushort", 1, "ushort", 32, "uint", b.Size, "uint", pos, o, e)
            DllCall("RtlMoveMemory", "ptr", o.Ptr + pos, "ptr", b, "uptr", b.Size), pos += b.Size
        }
        f := FileOpen(ruta, "w"), f.RawWrite(o), f.Close()
    }
    static Dibuja(n, col, dib, ruta) {
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", n, "int", n, "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &bm := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bm, "ptr*", &g := 0), this.g := g
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        k := n / 64, ch := n <= 24, x1 := ch ? 7 : 10, x2 := 64 - x1, y1 := ch ? 2 : 3, y2 := 64 - y1, d := ch ? 15 : 14, r := ch ? 4 : 5
        gr := Max(1, 1.5 * k) / k, x1 += gr / 2, x2 -= gr / 2, y1 += gr / 2, y2 -= gr / 2
        ; hoja con la punta doblada
        p := this.Camino([[x1, y1 + r, x1, y1, x1 + r, y1], [x2 - d, y1], [x2, y1 + d], [x2, y2 - r, x2, y2, x2 - r, y2], [x1 + r, y2, x1, y2, x1, y2 - r]], k)
        this.Rellena(p, 0xFFFFFFFF), this.Traza(p, 0xFF8A94A3, gr * k), DllCall("gdiplus\GdipDeletePath", "ptr", p)
        p := this.Camino([[x2 - d, y1], [x2, y1 + d], [x2 - d + r * 0.7, y1 + d, x2 - d, y1 + d, x2 - d, y1 + d - r * 0.7]], k)
        this.Rellena(p, 0xFFDDE2E9), this.Traza(p, 0xFF8A94A3, gr * k), DllCall("gdiplus\GdipDeletePath", "ptr", p)
        z := ch ? 1.22 : 1.06, X := (v) => (32 + (v - 32) * z) * k, Y := (v) => ((ch ? 39 : 37.5) + (v - 38) * z) * k
        w := Max(n <= 20 ? 1.35 : 1.6, (ch ? 4.2 : 3.4) * k), c := 0xFF000000 | col
        loop parse dib, "|" {
            q := StrSplit(A_LoopField, " ")
            switch q[1] {
                case "P", "W":
                    m := (q.Length - 1) // 2, b := Buffer(m * 8)
                    loop m
                        NumPut("float", X(q[A_Index * 2]), "float", Y(q[A_Index * 2 + 1]), b, (A_Index - 1) * 8)
                    pl := this.Lapiz(q[1] = "W" ? 0xFFFFFFFF : c, w), DllCall("gdiplus\GdipDrawLines", "ptr", g, "ptr", pl, "ptr", b, "int", m), DllCall("gdiplus\GdipDeletePen", "ptr", pl)
                case "C":
                    a := Max(q[4] * z * k, w * 0.85), DllCall("gdiplus\GdipCreateSolidFill", "uint", c, "ptr*", &br := 0)
                    DllCall("gdiplus\GdipFillEllipse", "ptr", g, "ptr", br, "float", X(q[2]) - a, "float", Y(q[3]) - a, "float", a * 2, "float", a * 2), DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
                case "R", "F":
                    a := q[2], b := q[3], e := a + q[4], f := b + q[5], s := q[6]
                    p := this.Camino([[a, b + s, a, b, a + s, b], [e - s, b, e, b, e, b + s], [e, f - s, e, f, e - s, f], [a + s, f, a, f, a, f - s]], 1, X, Y)
                    (q[1] = "F") ? this.Rellena(p, c) : this.Traza(p, c, w), DllCall("gdiplus\GdipDeletePath", "ptr", p)
            }
        }
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), id := Buffer(16)
        DllCall("ole32\CLSIDFromString", "wstr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", id)      ; PNG
        s := DllCall("gdiplus\GdipSaveImageToFile", "ptr", bm, "wstr", ruta, "ptr", id, "ptr", 0), DllCall("gdiplus\GdipDisposeImage", "ptr", bm)
        if s
            throw Error("ícono")
    }
    ; figura cerrada: [x, y] es una punta, [x, y, esquina, x, y] una esquina redondeada
    static Camino(L, k, X := 0, Y := 0) {
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &p := 0), X := X ? X : (v) => v * k, Y := Y ? Y : (v) => v * k, u := 0
        for q in L.Clone() {
            if u
                DllCall("gdiplus\GdipAddPathLine", "ptr", p, "float", X(u[1]), "float", Y(u[2]), "float", X(q[1]), "float", Y(q[2]))
            if (q.Length = 6) {
                f := 0.55, DllCall("gdiplus\GdipAddPathBezier", "ptr", p, "float", X(q[1]), "float", Y(q[2]), "float", X(q[1] + (q[3] - q[1]) * f), "float", Y(q[2] + (q[4] - q[2]) * f)
                    , "float", X(q[5] + (q[3] - q[5]) * f), "float", Y(q[6] + (q[4] - q[6]) * f), "float", X(q[5]), "float", Y(q[6])), u := [q[5], q[6]]
            } else
                u := q
        }
        DllCall("gdiplus\GdipClosePathFigure", "ptr", p)
        return p
    }
    static Rellena(p, c) {
        DllCall("gdiplus\GdipCreateSolidFill", "uint", c, "ptr*", &b := 0), DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", b, "ptr", p), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
    }
    static Traza(p, c, w) {
        l := this.Lapiz(c, w), DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", l, "ptr", p), DllCall("gdiplus\GdipDeletePen", "ptr", l)
    }
    static Lapiz(c, w) {
        DllCall("gdiplus\GdipCreatePen1", "uint", c, "float", w, "int", 2, "ptr*", &l := 0), DllCall("gdiplus\GdipSetPenLineCap197819", "ptr", l, "int", 2, "int", 2, "int", 0), DllCall("gdiplus\GdipSetPenLineJoin", "ptr", l, "int", 2)
        return l
    }
}

; ══════════════════════════ VENTANA ═══════════════════════════════════
class Ventana {
    static Abre(quitar) {
        this.anterior := RegRead(REG_APP, "DisplayVersion", "")
        this.quitar := quitar
        g := this.g := Gui("-MinimizeBox -MaximizeBox", quitar ? Tx("Desinstalar ", "Uninstall ") APP : Tx("Instalar ", "Install ") APP)
        g.BackColor := "202020", g.MarginX := 0, g.MarginY := 0
        for q in [[20, 1], [33, 2], [35, 0x202020]]         ; barra oscura, esquinas redondeadas, mismo color
            try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "int", q[1], "int*", q[2], "int", 4)
        try {
            if A_IsCompiled
                g.Add("Picture", "x28 y26 w64 h64 Icon1", A_ScriptFullPath)
            else
                g.Add("Picture", "x28 y26 w64 h64", "BlocModerno.ico")
        }
        this.tit := this.Texto(APP, 110, 28, 330, 32, 17, "FFFFFF", "Segoe UI Semibold")
        this.sub := this.Texto("", 110, 62, 330, 24, 10, "B8B8B8")
        this.men := this.Texto("", 28, 112, 412, 44, 10, "D8D8D8")
        this.c1 := this.Casilla(162)
        this.barra := g.Add("Progress", "x28 y176 w412 h6 Background3A3A3A c60CDFF Hidden")
        this.sec := this.Boton(208, "2D2D2D", "FFFFFF"), this.pri := this.Boton(328, "60CDFF", "101010")
        g.Add("Button", "x-90 y0 w20 h20 Default", "").OnEvent("Click", (*) => this.pri.v.Call())
        g.OnEvent("Close", (*) => ExitApp()), g.OnEvent("Escape", (*) => ExitApp())
        if quitar
            this.PantQuitar()
        else
            this.PantInicio()
        g.Show("w468 h298")
    }
    static Texto(t, x, y, w, h, tam, col, f := "Segoe UI") {
        this.g.SetFont("s" tam " c" col " norm", f)
        return this.g.Add("Text", Format("x{} y{} w{} h{} BackgroundTrans", x, y, w, h), t)
    }
    static Casilla(y) {
        c := this.g.Add("CheckBox", "x28 y" y " w20 h22 Hidden")
        try DllCall("uxtheme\SetWindowTheme", "ptr", c.Hwnd, "str", "DarkMode_Explorer", "ptr", 0)
        t := this.Texto("", 52, y + 1, 390, 22, 10, "E8E8E8")
        t.OnEvent("Click", (*) => c.Value := !c.Value), t.OnEvent("DoubleClick", (*) => c.Value := !c.Value)
        return {c: c, t: t}
    }
    static Pon(q, t, v) {
        q.c.Visible := q.t.Visible := t != "", q.t.Value := t, q.c.Value := v
    }
    static Boton(x, fondo, col) {
        o := {v: (*) => 0, fondo: fondo, col: col, b: this.g.Add("Picture", "x" x " y240 w112 h34 Hidden Background202020")}
        o.b.OnEvent("Click", (*) => o.v.Call()), o.b.OnEvent("DoubleClick", (*) => o.v.Call())
        return o
    }
    static PonB(o, t, fn) {
        o.v := fn
        if (t != "")
            o.b.Value := "HBITMAP:" this.DibujaB(t, o.fondo, o.col)
        o.b.Visible := t != ""
        WinRedraw(this.g.Hwnd)
    }
    ; dibuja el botón redondeado con GDI+ al tamaño exacto de la pantalla
    static DibujaB(t, fondo, col) {
        static tok := 0
        if !tok {
            DllCall("LoadLibrary", "str", "gdiplus"), si := Buffer(24, 0), NumPut("uint", 1, si)
            DllCall("gdiplus\GdiplusStartup", "ptr*", &tok, "ptr", si, "ptr", 0)
        }
        e := A_ScreenDPI / 96, w := Round(112 * e), h := Round(34 * e), d := 12 * e
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &bm := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bm, "ptr*", &gr := 0)
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 4), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", gr, "int", 4), DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", gr, "int", 4)
        DllCall("gdiplus\GdipGraphicsClear", "ptr", gr, "uint", 0xFF202020)
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &ca := 0)
        for q in [[0, 0, 180], [w - d, 0, 270], [w - d, h - d, 0], [0, h - d, 90]]
            DllCall("gdiplus\GdipAddPathArc", "ptr", ca, "float", q[1], "float", q[2], "float", d, "float", d, "float", q[3], "float", 90)
        DllCall("gdiplus\GdipClosePathFigure", "ptr", ca)
        DllCall("gdiplus\GdipCreateSolidFill", "uint", Integer("0xFF" fondo), "ptr*", &b1 := 0), DllCall("gdiplus\GdipCreateSolidFill", "uint", Integer("0xFF" col), "ptr*", &b2 := 0)
        DllCall("gdiplus\GdipFillPath", "ptr", gr, "ptr", b1, "ptr", ca)
        fa := 0, est := 0
        if DllCall("gdiplus\GdipCreateFontFamilyFromName", "str", "Segoe UI Semibold", "ptr", 0, "ptr*", &fa)
            est := 1, DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "ptr*", &fa)
        DllCall("gdiplus\GdipCreateFont", "ptr", fa, "float", 13.5 * e, "int", est, "int", 2, "ptr*", &fu := 0)
        DllCall("gdiplus\GdipCreateStringFormat", "int", 0x1000, "int", 0, "ptr*", &fo := 0)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", fo, "int", 1), DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", fo, "int", 1)
        rc := Buffer(16), NumPut("float", 0, "float", -e / 2, "float", w, "float", h, rc)
        DllCall("gdiplus\GdipDrawString", "ptr", gr, "str", t, "int", -1, "ptr", fu, "ptr", rc, "ptr", fo, "ptr", b2)
        DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "ptr", bm, "ptr*", &hb := 0, "uint", 0xFF202020)
        DllCall("gdiplus\GdipDeleteFont", "ptr", fu), DllCall("gdiplus\GdipDeleteFontFamily", "ptr", fa), DllCall("gdiplus\GdipDeleteStringFormat", "ptr", fo)
        DllCall("gdiplus\GdipDeleteBrush", "ptr", b1), DllCall("gdiplus\GdipDeleteBrush", "ptr", b2), DllCall("gdiplus\GdipDeletePath", "ptr", ca)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr), DllCall("gdiplus\GdipDisposeImage", "ptr", bm)
        return hb
    }
    static PantInicio() {
        a := this.anterior, n := a = "" ? 0 : VerCompare(VERSION, a)
        this.sub.Value := Tx("Versión ", "Version ") VERSION (a != "" && n ? Tx("   ·   instalada: ", "   ·   installed: ") a : "")
        this.men.Value := a = "" ? Tx("Se instala solo para tu usuario y no necesita permisos de administrador.", "It installs only for your user and doesn't need administrator rights.")
            : n > 0 ? Tx("Se va a actualizar. Tus ajustes y borradores se conservan.", "It will be updated. Your settings and drafts are kept.")
            : n = 0 ? Tx("Esta versión ya está instalada. Podés volver a instalarla o quitarla.", "This version is already installed. You can reinstall or remove it.")
            : Tx("Tenés instalada una versión más nueva que esta.", "You have a newer version installed than this one.")
        this.Pon(this.c1, Tx("Crear un acceso directo en el escritorio", "Create a desktop shortcut"), a = "" || FileExist(ACCESO_ESCR) != "")
        this.PonB(this.pri, a = "" ? Tx("Instalar", "Install") : n > 0 ? Tx("Actualizar", "Update") : n = 0 ? Tx("Reinstalar", "Reinstall") : Tx("Instalar igual", "Install anyway"), (*) => this.Hace())
        if (a = "")
            this.PonB(this.sec, Tx("Cancelar", "Cancel"), (*) => ExitApp())
        else
            this.PonB(this.sec, Tx("Desinstalar", "Uninstall"), (*) => (this.quitar := true, this.PantQuitar()))
    }
    static PantQuitar() {
        this.sub.Value := Tx("Desinstalar", "Uninstall")
        this.men.Value := Tx("Se van a quitar el programa y sus accesos directos.", "The program and its shortcuts will be removed.")
        this.Pon(this.c1, Tx("Borrar también mis ajustes, borradores y versiones anteriores", "Also delete my settings, drafts and earlier versions"), 0)
        this.PonB(this.pri, Tx("Desinstalar", "Uninstall"), (*) => this.Hace()), this.PonB(this.sec, Tx("Cancelar", "Cancel"), (*) => ExitApp())
    }
    static AbreApp() {
        static abriendo := false
        if abriendo                                         ; evita abrirla dos veces con un doble clic
            return
        abriendo := true
        try Run('"' CARPETA "\" EXE '"', CARPETA, , &pid)
        catch {
            abriendo := false, this.men.Value := Tx("No se pudo abrir. Probá desde el menú Inicio.", "Couldn't open it. Try from the Start menu.")
            return
        }
        ; el instalador le cede el foco y recién se cierra cuando el programa ya está adelante
        DllCall("AllowSetForegroundWindow", "uint", pid)
        DetectHiddenWindows(false)
        if (h := WinWait("ahk_pid " pid, , 8)) {
            WinActivate(h)
            WinWaitActive(h, , 2)
        }
        ExitApp()
    }
    static Hace() {
        q := this.quitar, op1 := this.c1.c.Value
        this.Pon(this.c1, "", 0), this.PonB(this.pri, "", (*) => 0), this.PonB(this.sec, "", (*) => 0)
        this.men.Value := q ? Tx("Desinstalando…", "Uninstalling…") : Tx("Instalando…", "Installing…"), this.barra.Value := 15, this.barra.Visible := true
        Sleep(150)
        try {
            if q
                Desinstala(op1)
            else
                Instala(op1)
        } catch Error as e {
            this.barra.Visible := false, this.men.Value := e.Message
            this.PonB(this.pri, Tx("Reintentar", "Try again"), (*) => this.Hace()), this.PonB(this.sec, Tx("Cerrar", "Close"), (*) => ExitApp())
            this.c1.c.Value := op1
            return
        }
        loop 17
            this.barra.Value := 15 + A_Index * 5, Sleep(15)
        this.barra.Visible := false
        if q
            this.sub.Value := Tx("Desinstalado", "Uninstalled"), this.men.Value := Tx("Listo, se quitó de tu equipo.", "Done, it was removed from your computer.") (op1 ? "" : Tx(" Tus ajustes y borradores quedaron guardados por si lo volvés a instalar.", " Your settings and drafts were kept in case you install it again."))
        else {
            this.sub.Value := Tx("Versión ", "Version ") VERSION, this.men.Value := Tx("Listo. Lo encontrás en el menú Inicio como «", "Done. You'll find it in the Start menu as “") APP Tx("».", "”.")
            this.PonB(this.sec, Tx("Cerrar", "Close"), (*) => ExitApp()), this.PonB(this.pri, Tx("Abrir", "Open"), (*) => this.AbreApp())
            return
        }
        this.PonB(this.pri, Tx("Cerrar", "Close"), (*) => ExitApp())
    }
}
