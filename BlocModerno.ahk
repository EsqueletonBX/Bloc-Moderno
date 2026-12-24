;@Ahk2Exe-SetDescription Bloc Moderno
;@Ahk2Exe-SetProductName Bloc Moderno
;@Ahk2Exe-SetCompanyName EsqueletonBX
;@Ahk2Exe-SetCopyright © 2026 EsqueletonBX
;@Ahk2Exe-SetFileVersion 1.6.0
;@Ahk2Exe-SetProductVersion 1.6.0
;@Ahk2Exe-SetOrigFilename BlocModerno.exe

#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
#DllLoad gdiplus
#DllLoad dwmapi
#DllLoad msvcrt
; ══════════════════════════════════════════════════════════════════
;  BLOC MODERNO  ·  AutoHotkey v2.0.35
;  Bloc de notas con pestañas. Un solo archivo, sin librerías externas.
;  Temas: Mica · Mica Alt · Acrílico · Sólido · HyperGlass
;
;  Índice:  Gfx (dibujo) · Tema (colores y materiales) · Papel (vidrio) ·
;           Ed (campos chicos) · Hoja (una pestaña) · Arch (archivos) · App
; ══════════════════════════════════════════════════════════════════
KeyHistory(0)
ListLines(0)
App.Start()
Critical("Off")

; ══════════════════════════ DIBUJO (GDI+) ═════════════════════════════
class Gfx {
    static hdc := 0, hbm := 0, viejo := 0, bmp := 0, g := 0, esc := 1
    static pinceles := Map(), lapices := Map(), fuentes := Map(), formatos := Map()
    static fam := Map(), iconos := Map(), letra := "Nítido"
    static x1 := -1e9, y1 := -1e9, x2 := 1e9, y2 := 1e9     ; zona que se está redibujando
    static Fuera(x, y, w, h) => x > this.x2 || y > this.y2 || x + w < this.x1 || y + h < this.y1
    static Zona(z := 0) {
        this.x1 := z ? z[1] : -1e9, this.y1 := z ? z[2] : -1e9, this.x2 := z ? z[1] + z[3] : 1e9, this.y2 := z ? z[2] + z[4] : 1e9
    }

    static Init() {
        si := Buffer(24, 0), NumPut("uint", 1, si)
        DllCall("gdiplus\GdiplusStartup", "ptr*", &t := 0, "ptr", si, "ptr", 0)
        this.fam["n"] := this.Familia(["Segoe UI", "Tahoma", "Arial"], &h)
        this.fam["s"] := this.Familia(["Segoe UI Semibold"], &h)
        this.fam["l"] := this.Familia(["Segoe UI", "Tahoma", "Arial"], &h2)
        this.fam["m"] := this.Familia(["Cascadia Mono", "Consolas", "DejaVu Sans Mono", "Courier New"], &h2)
        this.negrita := !this.fam["s"]
        if this.negrita
            this.fam["s"] := this.fam["n"]
        SetTimer(ObjBindMethod(this, "Recorta"), -6000)    ; ya arrancó: lo que usó para abrirse se lo devuelve a Windows
    }
    ; Devuelve a Windows la memoria que el programa ya no está usando (la de arrancar, la de una pantalla que
    ; se cerró). No pierde nada: si vuelve a necesitar algo, Windows se lo da al instante
    static Recorta(*) => DllCall("psapi\EmptyWorkingSet", "ptr", -1)
    static Familia(lista, &hay) {
        for n in lista
            if !DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", n, "ptr", 0, "ptr*", &f := 0) && f {
                hay := true
                return f
            }
        hay := false
        if (lista.Length > 2)
            DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "ptr*", &f := 0)
        return lista.Length > 2 ? f : 0
    }
    static Lienzo(pw, ph) {
        if this.g {
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", this.g), DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
            DllCall("SelectObject", "ptr", this.hdc, "ptr", this.viejo), DllCall("DeleteObject", "ptr", this.hbm)
            DllCall("DeleteDC", "ptr", this.hdc)
        }
        bi := Buffer(40, 0)
        NumPut("uint", 40, "int", pw, "int", -ph, "ushort", 1, "ushort", 32, bi)
        this.hdc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        this.hbm := DllCall("CreateDIBSection", "ptr", this.hdc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        this.viejo := DllCall("SelectObject", "ptr", this.hdc, "ptr", this.hbm, "ptr")
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", pw, "int", ph, "int", pw * 4, "int", 0xE200B, "ptr", bits, "ptr*", &b := 0)
        this.bmp := b, this.w := pw, this.h := ph
        this.Contexto(b)
    }
    static Contexto(b) {
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", b, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", g, "int", this.Suavizado())
        DllCall("gdiplus\GdipScaleWorldTransform", "ptr", g, "float", this.esc, "float", this.esc, "int", 0)
        this.g := g
    }
    ; ¿el botón principal del mouse está apretado ahora mismo? Pregunta al mouse directamente:
    ; GetKeyState contesta según el último aviso leído, y si el de «soltó» se perdió, sigue diciendo que sí
    static BotonAbajo() => DllCall("GetAsyncKeyState", "int", DllCall("GetSystemMetrics", "int", 23) ? 2 : 1, "short") < 0
    static Seccion(pw, ph, &hb, &bits) {                    ; superficie de 32 bits con su propio DC
        bi := Buffer(40, 0), NumPut("uint", 40, "int", pw, "int", -ph, "ushort", 1, "ushort", 32, bi)
        dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        hb := DllCall("CreateDIBSection", "ptr", dc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        DllCall("SelectObject", "ptr", dc, "ptr", hb)
        return dc
    }
    ; copia directa de una zona entre el lienzo y otra superficie (guarda = del lienzo hacia afuera)
    static Trae(dc, z, guarda := false) {
        DllCall("gdiplus\GdipFlush", "ptr", this.g, "int", 1), k := this.esc
        x := Max(0, Floor(z[1] * k)), y := Max(0, Floor(z[2] * k)), w := Min(this.w, Ceil((z[1] + z[3]) * k)) - x, h := Min(this.h, Ceil((z[2] + z[4]) * k)) - y
        DllCall("BitBlt", "ptr", guarda ? dc : this.hdc, "int", x, "int", y, "int", w, "int", h, "ptr", guarda ? this.hdc : dc, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("GdiFlush")
    }
    ; 5: ClearType, el más nítido, solo sobre fondo opaco · 3: ajustado a los píxeles · 4: suave
    static Suavizado() => this.letra = "Suave" ? 4 : Tema.opaco ? 5 : 3
    static Limpia(c) => DllCall("gdiplus\GdipGraphicsClear", "ptr", this.g, "uint", c)
    static Pincel(c) {
        if this.pinceles.Has(c)
            return this.pinceles[c]
        if (this.pinceles.Count > 400) {
            for , p in this.pinceles
                DllCall("gdiplus\GdipDeleteBrush", "ptr", p)
            this.pinceles.Clear()
        }
        DllCall("gdiplus\GdipCreateSolidFill", "uint", c, "ptr*", &p := 0)
        return this.pinceles[c] := p
    }
    static Lapiz(c, t) {
        k := c "|" t
        if this.lapices.Has(k)
            return this.lapices[k]
        if (this.lapices.Count > 400) {
            for , p in this.lapices
                DllCall("gdiplus\GdipDeletePen", "ptr", p)
            this.lapices.Clear()
        }
        DllCall("gdiplus\GdipCreatePen1", "uint", c, "float", t, "int", 2, "ptr*", &p := 0)
        DllCall("gdiplus\GdipSetPenLineCap197819", "ptr", p, "int", 2, "int", 2, "int", 0)
        DllCall("gdiplus\GdipSetPenLineJoin", "ptr", p, "int", 2)
        return this.lapices[k] := p
    }
    static Camino(x, y, w, h, r) {
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &p := 0)
        if (Tema.redondo && r >= 4 && r <= 7)               ; controles más redondos; el borde de la ventana (8, o 7,4 con el grosor) queda
            r *= 1.75                                       ; igual, para que coincida con la esquina que pone Windows
        r := Min(r, w / 2, h / 2)
        if (r <= 0)
            DllCall("gdiplus\GdipAddPathRectangle", "ptr", p, "float", x, "float", y, "float", w, "float", h)
        else {
            d := r * 2
            for q in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
                DllCall("gdiplus\GdipAddPathArc", "ptr", p, "float", q[1], "float", q[2], "float", d, "float", d, "float", q[3], "float", 90)
            DllCall("gdiplus\GdipClosePathFigure", "ptr", p)
        }
        return p
    }
    static Caja(x, y, w, h, r, c) {
        if (w <= 0 || h <= 0 || !(c >> 24) || this.Fuera(x, y, w, h))
            return
        p := this.Camino(x, y, w, h, r)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", this.Pincel(c), "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    static Borde(x, y, w, h, r, c, t := 1) {
        if this.Fuera(x, y, w, h)
            return
        p := this.Camino(x + t / 2, y + t / 2, w - t, h - t, r - t / 2)
        if (Tema.redondo && c = Tema.P.borde && h > 8) {    ; borde de vidrio: más claro arriba, casi nada abajo
            d := Tema.P.oscuro
            DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", this.RectF(x, y - 1, w, h + 2), "uint", d ? 0x4CFFFFFF : 0xE6FFFFFF, "uint", d ? 0x0CFFFFFF : 0x26FFFFFF, "int", 1, "int", 0, "ptr*", &b := 0)
            DllCall("gdiplus\GdipCreatePen2", "ptr", b, "float", t, "int", 2, "ptr*", &pn := 0)
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", pn, "ptr", p)
            DllCall("gdiplus\GdipDeletePen", "ptr", pn), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
        } else
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    ; degradado lineal vertical (vert) u horizontal
    static Degrade(x, y, w, h, r, c1, c2, modo := 1) {
        rc := this.RectF(x - 1, y - 1, w + 2, h + 2)
        DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", rc, "uint", c1, "uint", c2, "int", modo, "int", 0, "ptr*", &b := 0)
        p := this.Camino(x, y, w, h, r)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", b, "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
    }
    static RectF(x, y, w, h) {
        b := Buffer(16), NumPut("float", x, "float", y, "float", w, "float", h, b)
        return b
    }
    static Linea(x1, y1, x2, y2, c, t := 1) => DllCall("gdiplus\GdipDrawLine", "ptr", this.g, "ptr", this.Lapiz(c, t)
        , "float", x1, "float", y1, "float", x2, "float", y2)
    static Curva(pts, c, t) {                       ; pts: [x1, y1, x2, y2, ...]
        n := pts.Length // 2
        if (n < 2)
            return
        b := Buffer(n * 8)
        for v in pts
            NumPut("float", v, b, (A_Index - 1) * 4)
        DllCall("gdiplus\GdipDrawLines", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", b, "int", n)
    }
    static Punto(cx, cy, r, c) => DllCall("gdiplus\GdipFillEllipse", "ptr", this.g, "ptr", this.Pincel(c)
        , "float", cx - r, "float", cy - r, "float", r * 2, "float", r * 2)
    static Aro(cx, cy, r, c, t) => DllCall("gdiplus\GdipDrawEllipse", "ptr", this.g, "ptr", this.Lapiz(c, t)
        , "float", cx - r, "float", cy - r, "float", r * 2, "float", r * 2)
    ; lo que cae fuera del recorte ni se intenta dibujar
    static Recorte(x, y, w, h) => (this.x1 := x, this.y1 := y, this.x2 := x + w, this.y2 := y + h, DllCall("gdiplus\GdipSetClipRect", "ptr", this.g, "float", x, "float", y, "float", w, "float", h, "int", 0))
    static SinRecorte() => (this.Zona(), DllCall("gdiplus\GdipResetClip", "ptr", this.g))

    static Fuente(tam, f) {
        k := tam "|" f
        if this.fuentes.Has(k)
            return this.fuentes[k]
        DllCall("gdiplus\GdipCreateFont", "ptr", this.fam[f], "float", tam, "int", f = "s" && this.negrita ? 1 : 0, "int", 2, "ptr*", &h := 0)
        return this.fuentes[k] := h
    }
    static Formato(al, corta) {
        k := al * 2 + corta
        if this.formatos.Has(k)
            return this.formatos[k]
        DllCall("gdiplus\GdipStringFormatGetGenericTypographic", "ptr*", &g := 0)
        DllCall("gdiplus\GdipCloneStringFormat", "ptr", g, "ptr*", &f := 0)
        DllCall("gdiplus\GdipSetStringFormatFlags", "ptr", f, "int", 0x5804)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", f, "int", al)
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", f, "int", 1)
        DllCall("gdiplus\GdipSetStringFormatTrimming", "ptr", f, "int", corta ? 3 : 0)
        return this.formatos[k] := f
    }
    ; al: 0 izquierda, 1 centro, 2 derecha.  f: n normal, s seminegrita, l grande, m monoespaciada
    static Texto(t, x, y, w, h, tam, c, al := 0, f := "n", corta := false) => this.TextoC(Tr(t), x, y, w, h, tam, c, al, f, corta)
    static TextoC(t, x, y, w, h, tam, c, al := 0, f := "n", corta := false) {
        if (t = "" || this.Fuera(x, y, w, h))
            return
        DllCall("gdiplus\GdipDrawString", "ptr", this.g, "wstr", t, "int", -1, "ptr", this.Fuente(tam, f)
            , "ptr", this.RectF(x, y, w, h), "ptr", this.Formato(al, corta), "ptr", this.Pincel(c))
    }
    static Mide(t, tam, f := "n") => this.MideC(Tr(t), tam, f)
    static MideC(t, tam, f := "n") {
        if (t = "")
            return 0
        r := Buffer(16, 0)
        DllCall("gdiplus\GdipMeasureString", "ptr", this.g, "wstr", t, "int", -1, "ptr", this.Fuente(tam, f)
            , "ptr", this.RectF(0, 0, 0, 0), "ptr", this.Formato(0, false), "ptr", r, "ptr", 0, "ptr", 0)
        return NumGet(r, 8, "float")
    }

    ; ── Iconos de línea en una grilla de 24×24 ─────────────────────────
    ; P polilínea · C círculo · D punto · R rectángulo redondeado · A arco
    static dib := Map(
        "ajus", "P 3 7 13 7|P 19 7 21 7|C 16 7 2.6|P 3 17 5 17|P 11 17 21 17|C 8 17 2.6",
        "min", "P 5 12 19 12",
        "maxi", "R 5 5 14 14 2",
        "rest", "R 4 8 12 12 2|P 9 4.5 17.5 4.5 19.5 6.5 19.5 15",
        "cerrar", "P 6 6 18 18|P 18 6 6 18",
        "ok", "P 4 12.5 9.5 18 20 6.5",
        "abajo", "P 7 9.5 12 14.5 17 9.5",
        "combo", "P 8 9 12 5 16 9|P 8 15 12 19 16 15",
        "mas", "P 12 5 12 19|P 5 12 19 12",
        "arriba", "P 7 14.5 12 9.5 17 14.5",
        "hoja", "P 14 3 6 3 6 21 18 21 18 7 14 3|P 9.5 11 14.5 11|P 9.5 15.5 14.5 15.5",
        "letra", "P 3 19 8.5 5 14 19|P 5 14.5 12 14.5|P 16 10 21 10|P 18.5 10 18.5 19",
        "lista", "D 4 6 1.4|D 4 12 1.4|D 4 18 1.4|P 9 6 21 6|P 9 12 21 12|P 9 18 21 18",
        "cursiva", "P 10 4.5 18 4.5|P 6 19.5 14 19.5|P 14.5 4.5 9.5 19.5",
        "tacha", "P 17.5 7 15.5 5 12 4.5 8.5 5.2 7 7.5 8 10 12 12 16 14 17 16.5 15.5 19 12 19.6 8.5 19 6.5 17|P 3.5 12 20.5 12",
        "cod", "P 8 7 3 12 8 17|P 16 7 21 12 16 17",
        "enlace", "R 2.5 8 10.5 8 4|R 11 8 10.5 8 4",
        "tabla", "R 3 4 18 16 2|P 3 10 21 10|P 12 4 12 20",
        "limpia", "P 4 5 15 5|P 9.5 5 9.5 18|P 14.5 13.5 20.5 19.5|P 20.5 13.5 14.5 19.5",
        "lupa", "C 10.5 10.5 6.5|P 15.5 15.5 21 21",
        "ajuste", "P 3 5 21 5|P 3 19 9 19|P 3 12 17 12 19.5 12.8 20.5 15.5 19.5 18.2 17 19 13 19|P 15.5 16.5 13 19 15.5 21.5")
    static Icono(n, x, y, tam, c, t := 1.6) {
        if this.Fuera(x, y, tam, tam)
            return
        if !this.iconos.Has(n) {
            r := []
            loop parse this.dib[n], "|"
                r.Push(StrSplit(A_LoopField, " "))
            this.iconos[n] := r
        }
        k := tam / 24
        for q in this.iconos[n]
            switch q[1] {
                case "P":
                    pts := []
                    loop q.Length - 1
                        pts.Push((A_Index & 1 ? x : y) + q[A_Index + 1] * k)
                    this.Curva(pts, c, t)
                case "C": this.Aro(x + q[2] * k, y + q[3] * k, q[4] * k, c, t)
                case "D": this.Punto(x + q[2] * k, y + q[3] * k, q[4] * k, c)
                case "R":
                    p := this.Camino(x + q[2] * k, y + q[3] * k, q[4] * k, q[5] * k, q[6] * k)
                    DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", p)
                    DllCall("gdiplus\GdipDeletePath", "ptr", p)
            }
    }
}

; ══════════════════════════ TEMA Y MATERIALES ═════════════════════════
class Tema {
    static materiales := ["Mica", "Mica Alt", "Acrílico", "Sólido", "HyperGlass"]
    static material := "Acrílico", modo := "Sistema", acento := "Sistema"
    static colores := Map("Celeste", [0x60CDFF, 0x005FB8], "Menta", [0x6CD9B0, 0x0B7A55], "Violeta", [0xC4A7FF, 0x6B3FC4]
        , "Rosa", [0xFF9CC8, 0xB8306F], "Naranja", [0xFFB26B, 0xB0530A], "Rojo", [0xFF99A4, 0xC42B1C], "Amarillo", [0xF9D65C, 0x7A5C00])
    static ordenCol := ["Sistema", "Celeste", "Menta", "Violeta", "Rosa", "Naranja", "Rojo", "Amarillo"]
    static P := {}, opaco := false, falso := false, motor := "Automático", falla := false, intens := "Normal", plano := false, tono := "Predeterminado", tonos := ["Predeterminado", "Grafito"]
    ; HyperGlass: los mismos ajustes que rustyfiles, de 0 a 100
    static vivo := true, escarcha := 52, tinte := 50, refraccion := 67, saturacion := 62, capa := 50, refMax := true, congela := true, vidrioWin := true, redondo := false
    ; los mismos valores de fábrica que rustyfiles
    static vidrioD := Map("escarcha", 52, "tinte", 50, "refraccion", 67, "saturacion", 62, "capa", 50), vidrioL := Map("vivo", 1, "refMax", 1, "congela", 1, "vidrioWin", 1)
    static LeeVidrio(L) {                                   ; L: (clave, valor si no está) => valor guardado
        for k, d in this.vidrioD
            try this.%k% := Max(0, Min(100, Integer(L(k, d))))
        for k, d in this.vidrioL
            this.%k% := L(k, d) = 1
    }
    static GuardaVidrio(d) {                                ; agrega al mapa de config lo del vidrio
        for k in this.vidrioD
            d[k] := this.%k%
        for k in this.vidrioL
            d[k] := this.%k% ? 1 : 0
    }

    static Col(rgb, a) => (Round(a * 255) << 24) | rgb
    static Mezcla(c1, c2, t) {
        r := 0
        for sh in [24, 16, 8, 0]
            a := c1 >> sh & 255, b := c2 >> sh & 255, r |= Round(a + (b - a) * t) << sh
        return r
    }
    static EsOscuro() {
        if (this.modo != "Sistema")
            return this.modo = "Oscuro"
        return !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 0)
    }
    static Acentos() {
        if (this.acento != "Sistema")
            return this.colores[this.acento]
        try {
            h := RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent", "AccentPalette")
            if (StrLen(h) >= 40)
                return [Integer("0x" SubStr(h, 9, 6)), Integer("0x" SubStr(h, 33, 6))]
        }
        return this.colores["Celeste"]
    }
    static Arma() {
        d := this.EsOscuro(), ac := this.Acentos()[d ? 1 : 2]
        C := ObjBindMethod(this, "Col"), t := d ? 0xFFFFFF : 0
        vidrio := this.material = "HyperGlass"
        this.redondo := vidrio && !this.plano               ; HyperGlass: controles más redondos y con borde de vidrio
        lum := (0.299 * (ac >> 16 & 255) + 0.587 * (ac >> 8 & 255) + 0.114 * (ac & 255))
        it := this.intens = "Más transparente" ? 0.55 : this.intens = "Más opaco" ? 1.6 : 1
        cp := this.capa / 100
        ; tonos lisos oscuros: ventana, panel y menús. Los mismos que usa rustyfiles cuando Windows no muestra la transparencia
        liso := this.tono = "Grafito" ? [0xFF202226, 0xFF1A1C1F, 0xFF2A2C2F] : this.plano && this.material = "Acrílico" ? [0xFF2D2D2D, 0xFF222222, 0xFF2F2F2F] : [0xFF202020, 0xFF1B1B1B, 0xFF2C2C2C]
        this.P := {
            oscuro: d,
            fondo: this.plano ? (d ? liso[1] : 0xFFEEF1F5) : C(d ? (this.tono = "Grafito" ? 0x202226 : 0x202020) : 0xF3F3F3, Min(0.95, it * (vidrio ? (this.win ? this.tinte / 100 * 0.4 : (d ? 0.32 : 0.44) * this.capa / 100) : d ? 0.40 : 0.30))),
            panel: this.plano ? (d ? liso[2] : 0xFFFAFBFD) : C(d ? 0x141414 : 0xFFFFFF, Min(0.95, it * (vidrio ? 0.80 * this.capa / 100 : d ? 0.45 : 0.50))),
            hoja: d ? liso[2] : 0xFFFBFCFD,
            tarjeta: d ? liso[3] : 0xFFF9F9F9,
            borde: C(t, d ? 0.08 : 0.09), divisor: C(t, 0.07),
            texto: C(t, d ? 0.97 : 0.92), texto2: C(t, d ? 0.82 : 0.70), texto3: C(t, d ? 0.60 : 0.55),
            sobre: C(t, d ? 0.07 : 0.045), aprieta: C(t, d ? 0.12 : 0.08), sel: C(t, d ? 0.09 : 0.065),
            ; HyperGlass: la capa de superficie decide cuánto tapan el vidrio las tarjetas, los botones y los campos
            num: vidrio && !this.plano ? (d ? C(0x3C3C3C, 0.08 + cp * 0.72) : C(0xFFFFFF, 0.25 + cp * 0.65)) : d ? C(0xFFFFFF, 0.085) : C(0xFFFFFF, 0.78),
            fun: vidrio && !this.plano ? (d ? C(0x2C2C2C, cp * 0.75) : C(0xFFFFFF, 0.10 + cp * 0.70)) : d ? C(0xFFFFFF, 0.042) : C(0xFFFFFF, 0.40),
            campo: vidrio && !this.plano ? (d ? C(0x161616, 0.10 + cp * 0.65) : C(0xFFFFFF, 0.30 + cp * 0.60)) : d ? C(0, 0.24) : C(0xFFFFFF, 0.75),
            acento: C(ac, 1), acento2: C(ac, d ? 0.20 : 0.14), acSel: C(ac, 0.35),
            enAcento: lum > 145 ? C(0, 0.90) : 0xFFFFFFFF, peligro: d ? 0xFFFF99A4 : 0xFFC42B1C
        }
    }
    static Dwm(h, atr, v) {
        try return DllCall("dwmapi\DwmSetWindowAttribute", "ptr", h, "int", atr, "uint*", v, "int", 4, "int")
        return -1
    }
    static win := false, porque := ""
    static UsaWindows() => this.material = "HyperGlass" && this.win
    static SinTransp() => !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1)
    static Aplica(h) {
        comp := Integer(StrSplit(A_OSVersion, ".")[3]), m := this.material
        ; Igual que RustyFiles: si Windows no muestra transparencias, todos menos HyperGlass usan el mismo tono liso
        this.plano := m = "Sólido" || m != "HyperGlass" && this.motor = "Automático" && (this.falla || this.SinTransp() || comp < (m = "Acrílico" ? 22621 : 22000))
        if (m = "Acrílico" && this.motor = "Automático")   ; igual que en rustyfiles: el acrílico es un gris liso, sin nada atrás
            this.plano := true
        ; HyperGlass con el motor de Windows: el desenfoque lo pone Windows, con la placa de video. En Windows 11 22H2
        ; o más nuevo, su acrílico; antes, el de Windows 10 si este programa lo tiene. Si no, el vidrio propio
        this.win := m = "HyperGlass" && this.vidrioWin && this.motor = "Automático" && !this.SinTransp() && (comp >= 22621 || comp >= 17134 && this.HasMethod("Compo"))
        this.porque := !this.vidrioWin ? "" : this.win ? (comp >= 22621 ? "Acrílico de Windows 11 (compilación " comp ")" : "Acrílico de Windows 10 (compilación " comp ")")
            : this.SinTransp() ? "Los efectos de transparencia de Windows están apagados: se usa el propio"
            : this.motor != "Automático" ? "El origen del efecto no está en Automático: se usa el propio"
            : "Esta versión de Windows (compilación " comp ") no lo tiene: se usa el propio"
        this.Arma(), d := this.P.oscuro
        this.Dwm(h, 20, d), this.Dwm(h, 33, 2)              ; barra oscura, esquinas redondeadas
        this.Dwm(h, 35, 0xFFFFFFFE)                         ; sin el color de acento de Windows en la franja del título
        this.Dwm(h, 34, m = "HyperGlass" ? 0xFFFFFFFE : 0xFFFFFFFF)     ; HyperGlass: sin el borde fino de Windows, el programa dibuja el suyo
        this.opaco := this.plano
        tipo := m = "Mica" ? 2 : m = "Acrílico" ? 3 : m = "Mica Alt" ? 4 : 1
        entera := false
        ; HyperGlass con el motor de Windows: el desenfoque lo pone Windows (con la placa de video). Si Windows
        ; no muestra transparencias, o es muy viejo, usa el vidrio propio
        this.falso := m != "Sólido" && (this.motor = "Fondo de pantalla" || this.motor = "Automático" && m = "HyperGlass" && !this.win)
        if (this.falso || this.plano)
            tipo := 0, m := ""
        if (this.win && comp >= 22621)                      ; Windows 11: su propio acrílico, detrás de toda la ventana
            this.Dwm(h, 38, 3), entera := true
        else if (tipo > 1 && comp >= 22621)                      ; Windows 11 22H2 o posterior
            this.Dwm(h, 38, tipo), entera := true
        else {
            if (comp >= 22621)
                this.Dwm(h, 38, 1)
            if (comp >= 22000)
                this.Dwm(h, 1029, tipo = 2 || tipo = 4)
            if (comp >= 22000 && (tipo = 2 || tipo = 4))
                entera := true
            else
                this.opaco := !this.falso                   ; Windows sin este material: fondo sólido
        }
        this.entera := entera, this.Margen(h)
        DllCall("SendMessageW", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", -1)     ; activa: si no, Windows pinta el material gris liso
        if (h = App.hwnd)
            Papel.Afinidad(h), App.PonPincel()
    }
    static entera := false
    ; el material solo va detrás de la barra de arriba y la de estado: así el texto siempre tiene fondo firme
    static Margen(h) {
        mg := Buffer(16, 0)
        if this.entera
            NumPut("int", Round(78 * Gfx.esc), "int", App.verEst ? Round(28 * Gfx.esc) : 0, mg, 8)
        else
            NumPut("int", 1, mg, 8)
        try DllCall("dwmapi\DwmExtendFrameIntoClientArea", "ptr", h, "ptr", mg)
    }
}

; ══════════════════════════ FONDO BORROSO PROPIO ══════════════════════
class Papel {
    static bmp := 0, clave := "", mon := [0, 0, 1, 1]
    static Ruta() {
        a := A_AppData "\Microsoft\Windows\Themes\TranscodedWallpaper"
        if FileExist(a)
            return a
        b := Buffer(1040, 0), DllCall("SystemParametersInfoW", "uint", 0x73, "uint", 520, "ptr", b, "uint", 0)
        return StrGet(b)
    }
    static Prepara(h) {                                     ; una copia chica y borrosa del fondo, del tamaño del monitor / 4
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        x := NumGet(mi, 4, "int"), y := NumGet(mi, 8, "int"), w := NumGet(mi, 12, "int") - x, al := NumGet(mi, 16, "int") - y
        k := x "|" y "|" w "|" al "|" Tema.material
        if (k = this.clave)
            return
        if this.bmp
            DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
        this.clave := k, this.mon := [x, y, w, al], im := 0, f := Tema.material = "HyperGlass" ? 14 : Tema.material = "Acrílico" ? 28 : 60
        sw := Max(4, w // f), sh := Max(4, al // f)
        ch := this.Nuevo(sw, sh, &g)
        c := DllCall("GetSysColor", "int", 1, "uint")
        DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", 0xFF000000 | (c & 255) << 16 | c & 0xFF00 | c >> 16 & 255)
        if ((r := this.Ruta()) != "" && FileExist(r) && !DllCall("gdiplus\GdipCreateBitmapFromFile", "wstr", r, "ptr*", &im) && im) {
            DllCall("gdiplus\GdipGetImageWidth", "ptr", im, "uint*", &iw := 0), DllCall("gdiplus\GdipGetImageHeight", "ptr", im, "uint*", &ih := 0)
            e := Max(sw / iw, sh / ih)                      ; ajuste «Rellenar»
            this.Copia(g, im, (sw - iw * e) / 2, (sh - ih * e) / 2, iw * e, ih * e, 0, 0, iw, ih)
            DllCall("gdiplus\GdipDisposeImage", "ptr", im)
        }
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g)
        this.bmp := this.Nuevo(w // 4, al // 4, &g), this.Copia(g, ch, 0, 0, w // 4, al // 4, 0, 0, sw, sh)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", ch)
    }
    static Nuevo(w, h, &g) {
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", 0, "int", 0xE200B, "ptr", 0, "ptr*", &b := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", b, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        return b
    }
    static Copia(g, im, x, y, w, h, sx, sy, sw, sh) {
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &a := 0), DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", a, "int", 3, "uint", 0, "int", 0)
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", im, "float", x, "float", y, "float", w, "float", h
            , "float", sx, "float", sy, "float", sw, "float", sh, "int", 2, "ptr", a, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", a)
    }
    static hdc := 0, hbm := 0, jdc := 0, jbm := 0, jw := 0, jh := 0, lista := ""
    static Monitor(h) {
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        return NumGet(mi, 4, "int") "|" NumGet(mi, 8, "int") "|" NumGet(mi, 12, "int") "|" NumGet(mi, 16, "int")
    }
    static Completa() {                                     ; el fondo borroso y teñido, a tamaño real
        if this.Vivo() {                                    ; HyperGlass en vivo: lo de atrás se copia de la pantalla
            this.mon := StrSplit(this.Monitor(App.hwnd), "|"), this.mon[3] -= this.mon[1], this.mon[4] -= this.mon[2]
            if this.hdc
                DllCall("DeleteDC", "ptr", this.hdc), DllCall("DeleteObject", "ptr", this.hbm)
            this.hdc := Gfx.Seccion(this.mon[3], this.mon[4], &hb, &bits), this.hbm := hb, this.hbits := bits
            ; hasta que llegue la primera copia: el tono del tema, no negro
            DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", this.mon[3], "int", this.mon[4], "int", this.mon[3] * 4, "int", 0xE200B, "ptr", bits, "ptr*", &im := 0)
            DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", im, "ptr*", &g := 0)
            DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", Tema.P.oscuro ? 0xFF1C1C1C : 0xFFF3F3F3)
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", im)
            this.clave := "vivo", this.reg := "", this.kPrev := ""
            return
        }
        this.Prepara(App.hwnd), w := this.mon[3], h := this.mon[4]
        if this.hdc
            DllCall("DeleteDC", "ptr", this.hdc), DllCall("DeleteObject", "ptr", this.hbm)
        this.hdc := Gfx.Seccion(w, h, &hb, &bits), this.hbm := hb, this.hbits := bits
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", w * 4, "int", 0xE200B, "ptr", bits, "ptr*", &im := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", im, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 3), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        this.Copia(g, this.bmp, 0, 0, w, h, 0, 0, w // 4, h // 4)
        d := Tema.P.oscuro, m := Tema.material
        q := m = "Mica" ? [0x202020, 0.62, 0xF3F3F3, 0.66] : m = "Mica Alt" ? [0x101010, 0.42, 0xDADADA, 0.55] : m = "Acrílico" ? [0x2C2C2C, 0.28, 0xFCFCFC, 0.36] : [0x101010, 0.05, 0xFFFFFF, 0.08]
        DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", Gfx.Pincel(Tema.Col(q[d ? 1 : 3], q[d ? 2 : 4])), "float", 0, "float", 0, "float", w, "float", h)
        DllCall("gdiplus\GdipFlush", "ptr", g, "int", 1), DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", im)
    }
    ; px, py: posición en pantalla para la que se arma (si no, la actual)
    static Junta(x, y, w, h, px := "", py := "") {          ; fondo + interfaz de una zona. Devuelve el DC listo para mostrar
        Critical
        if (this.ocupado || this.juntando) && this.jdc      ; se metió en el medio de otra: usa lo que ya está armado
            return this.jdc
        this.juntando := true
        try
            return this.Junta2(x, y, w, h, px, py)
        finally
            this.juntando := false
    }
    static juntando := false
    static Junta2(x, y, w, h, px, py) {
        k := this.Llave(App.hwnd)
        if (k != this.lista || this.clave = "")
            this.Completa(), this.lista := k
        if (this.jw != Gfx.w || this.jh != Gfx.h) {
            if this.jdc
                DllCall("DeleteDC", "ptr", this.jdc), DllCall("DeleteObject", "ptr", this.jbm)
            this.jdc := Gfx.Seccion(Gfx.w, Gfx.h, &hb, &bits), this.jbm := hb, this.jw := Gfx.w, this.jh := Gfx.h
        }
        if (px = "")
            b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", App.hwnd, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (this.Vivo() && !this.moviendo && this.reg != px "|" py "|" Gfx.w "|" Gfx.h "|" this.Ajustes())
            this.Captura(px, py)
        sx := px - this.mon[1] + x, sy := py - this.mon[2] + y
        if (sx < 0 || sy < 0 || sx + w > this.mon[3] || sy + h > this.mon[4])
            DllCall("PatBlt", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "uint", 0x42)
        DllCall("BitBlt", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "ptr", this.hdc, "int", sx, "int", sy, "uint", 0xCC0020)
        DllCall("gdi32\GdiAlphaBlend", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "ptr", Gfx.hdc, "int", x, "int", y, "int", w, "int", h, "uint", 0x01FF0000)
        return this.jdc
    }
    ; ── HyperGlass en vivo: copia lo que hay detrás de la ventana (íconos y otras ventanas) ──
    ; La ventana se excluye de las capturas de pantalla, así la copia muestra lo que tapa.
    static hbits := 0, reg := "", kPrev := "", fVive := 0, fuente := 0
    static cdc := 0, cbm := 0, cw := 0, ch := 0, sdc := 0, sbm := 0, sbits := 0, sAw := 0, sAh := 0, tdc := 0, tbm := 0, prev := Buffer(0), ocupado := false
    static vivoOk := Integer(StrSplit(A_OSVersion, ".")[3]) >= 19041          ; Windows 10 2004 o posterior
    static Llave(h) => this.Monitor(h) "|" Tema.material "|" Tema.P.oscuro "|" (this.Vivo() ? 1 : 0)      ; si cambia, hay que rehacer el fondo
    static Vivo() => this.vivoOk && Tema.vivo && Tema.falso && Tema.material = "HyperGlass"
    ; Para copiar lo de atrás, la ventana se saca de las capturas (afinidad). Solo se hace mientras
    ; el vidrio se está actualizando: si la ventana no está al frente, o justo antes de una captura
    ; de pantalla (Win+Mayús+S o Impr Pant), se vuelve a mostrar con la última imagen del vidrio.
    static afin := false, afinT := 0, pausa := 0, conTeclas := false      ; ojo: «teclas» chocaría con el método Teclas
    static PonAfin(h, on) {
        if (on = this.afin)
            return true
        if this.fuente                                      ; pruebas: no hace falta sacarla de las capturas
            return (this.afin := on, true)
        if !DllCall("SetWindowDisplayAffinity", "ptr", h, "uint", on ? 0x11 : 0) {
            if on
                this.vivoOk := false                        ; este Windows no lo deja: queda el fondo de pantalla
            return false
        }
        this.afin := on, this.afinT := A_TickCount + 150    ; Windows tarda un par de cuadros en aplicarlo
        return true
    }
    static moviendo := false, conMover := false
    static MMover(w, l, m, h) {                             ; 0x231 empieza a arrastrar · 0x232 lo suelta
        if (h != App.hwnd || !this.Vivo())
            return
        Critical
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (m = 0x231) {
            this.moviendo := false
            ; (se probó copiar en cada movimiento: con el procesador no llega a tiempo, quedan copias fantasma y se traba)
            if this.Captura(px, py, true)                   ; todo el monitor de una vez; si no se pudo, sigue copiando en cada movimiento
                this.moviendo := true, this.kPrev := ""
        } else if this.moviendo {
            this.moviendo := false, this.reg := "", this.kPrev := ""
            this.Junta(0, 0, Gfx.w, Gfx.h, px, py)          ; vuelve a copiar solo lo de atrás, con la refracción
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", this.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        }
    }
    static PuedeCopiar() => this.fuente || this.afin && A_TickCount >= this.afinT
    static Afinidad(h) {
        on := this.Vivo()
        if (on && !this.PonAfin(h, true))
            on := false
        if (!on && !this.fuente)                            ; sin vidrio propio: siempre vuelve a salir en las capturas
            DllCall("SetWindowDisplayAffinity", "ptr", h, "uint", 0), this.afin := false
        if !this.fVive
            this.fVive := ObjBindMethod(this, "Vive")
        SetTimer(this.fVive, on ? 120 : 0), this.clave := "", this.reg := "", this.Teclas(on)
        if (on && !this.conMover)
            OnMessage(0x231, ObjBindMethod(this, "MMover")), OnMessage(0x232, ObjBindMethod(this, "MMover")), this.conMover := true
    }
    static Teclas(on) {                                     ; atajos de captura de pantalla de Windows
        if (on = this.conTeclas)
            return
        for t in ["$#+s", "$PrintScreen", "$#PrintScreen", "$!PrintScreen"]
            try Hotkey(t, ObjBindMethod(this, "Foto", SubStr(t, 2)), on ? "On" : "Off")
        this.conTeclas := on
    }
    static Foto(tecla, *) {                                 ; antes de la captura, la ventana vuelve a aparecer
        this.pausa := A_TickCount + 3000
        if this.afin {
            this.PonAfin(App.hwnd, false)
            loop 2
                try DllCall("dwmapi\DwmFlush")
        }
        SendInput(tecla = "#+s" ? "{Blind}s" : "{Blind}{PrintScreen}")
    }
    static Ajustes() => Tema.escarcha "|" Tema.tinte "|" Tema.refraccion "|" Tema.saturacion "|" Tema.capa "|" Tema.P.oscuro "|" Tema.tono "|" (Tema.refMax && DllCall("IsZoomed", "ptr", App.hwnd))
    static Vive() {                                         ; cada 120 ms: si cambió lo de atrás, lo vuelve a mostrar
        Critical                                            ; sin esto, un dibujo podía meterse en el medio y cambiar las superficies que se están usando
        h := App.hwnd
        if (!this.Vivo() || !Gfx.g || !DllCall("IsWindowVisible", "ptr", h) || DllCall("IsIconic", "ptr", h))
            return
        if (A_TickCount < this.pausa)                      ; se está sacando una captura de pantalla
            return
        if (Tema.congela && DllCall("GetForegroundWindow", "ptr") != h)
            return this.PonAfin(h, false)                   ; congelado: no copia nada, así que puede salir en las capturas
        if !this.afin
            return this.PonAfin(h, true)                    ; volvió al frente: la saca de las capturas y espera a que se aplique
        if (App.pintando || App.sucio != "" || GetKeyState("LButton", "P") && App.HasOwnProp("arrastre") && App.arrastre)
            return
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (this.Llave(h) != this.lista || this.clave = "")
            return App.Refresca()
        if !this.Captura(px, py)
            return
        this.Junta(0, 0, Gfx.w, Gfx.h, px, py)
        dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
        DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", this.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", h, "ptr", dc)
    }
    static Suelta(dc, bm) {
        if dc
            DllCall("DeleteDC", "ptr", dc), DllCall("DeleteObject", "ptr", bm)
    }
    ; Copia la zona de la ventana (con margen), la desenfoca, la tiñe y la deja en el fondo.
    ; Devuelve false si lo de atrás no cambió desde la última vez.
    static Captura(px, py, todo := false) {
        Critical
        if this.ocupado                                     ; nunca dos a la vez: la segunda usaría superficies que la primera está cambiando
            return false
        this.ocupado := true
        try
            return this.Captura2(px, py, todo)
        finally
            this.ocupado := false
    }
    ; todo: copia el monitor entero (al empezar a arrastrar), para mover la ventana sin volver a copiar
    static Captura2(px, py, todo := false) {
        if !this.PuedeCopiar()                              ; la ventana todavía sale en la pantalla copiada: se copiaría a sí misma
            return false
        mx := this.mon[1], my := this.mon[2], ww := Gfx.w, wh := Gfx.h, m := 64
        x0 := Max(mx, px - m), y0 := Max(my, py - m), x1 := Min(mx + this.mon[3], px + ww + m), y1 := Min(my + this.mon[4], py + wh + m)
        if todo
            x0 := mx, y0 := my, x1 := mx + this.mon[3], y1 := my + this.mon[4]
        rw := x1 - x0, rh := y1 - y0
        if (rw <= 0 || rh <= 0)
            return false
        if (rw > this.cw || rh > this.ch)
            this.Suelta(this.cdc, this.cbm), this.cw := Max(rw, this.cw), this.ch := Max(rh, this.ch), this.cdc := Gfx.Seccion(this.cw, this.ch, &hb, &bits), this.cbm := hb
        pan := this.fuente || DllCall("GetDC", "ptr", 0, "ptr")              ; fuente: solo para las pruebas
        DllCall("BitBlt", "ptr", this.cdc, "int", 0, "int", 0, "int", rw, "int", rh, "ptr", pan, "int", x0, "int", y0, "uint", 0x40CC0020)
        if !this.fuente
            DllCall("ReleaseDC", "ptr", 0, "ptr", pan)
        ; se trabaja a la mitad del tamaño: alcanza para el desenfoque y es cuatro veces más rápido
        sw := Max(2, Ceil(rw / 2)), sh := Max(2, Ceil(rh / 2))
        if (sw > this.sAw || sh > this.sAh) {                ; solo cambia si la zona crece, nunca al mover la escarcha
            aw := Max(sw, Ceil(this.cw / 2) + 2), ah := Max(sh, Ceil(this.ch / 2) + 2)
            this.Suelta(this.sdc, this.sbm), this.Suelta(this.tdc, this.tbm), this.sdc := this.tdc := 0
            this.sdc := Gfx.Seccion(aw, ah, &hb, &bits), this.sbm := hb, this.sbits := bits
            this.tdc := Gfx.Seccion(aw, ah, &hb2, &bits2), this.tbm := hb2
            if (!bits || !bits2) {
                this.Suelta(this.sdc, this.sbm), this.Suelta(this.tdc, this.tbm), this.sdc := this.tdc := this.sAw := this.sAh := 0
                return false
            }
            this.sAw := aw, this.sAh := ah, this.prev := Buffer(aw * ah * 4, 0)
        }
        DllCall("SetStretchBltMode", "ptr", this.sdc, "int", 4), DllCall("SetBrushOrgEx", "ptr", this.sdc, "int", 0, "int", 0, "ptr", 0)
        DllCall("StretchBlt", "ptr", this.sdc, "int", 0, "int", 0, "int", sw, "int", sh, "ptr", this.cdc, "int", 0, "int", 0, "int", rw, "int", rh, "uint", 0xCC0020)
        DllCall("GdiFlush")
        aj := this.Ajustes(), k := x0 "|" y0 "|" rw "|" rh "|" px "|" py "|" ww "|" wh "|" aj, n := this.sAw * 4 * sh
        if (!todo && k == this.kPrev && DllCall("ntdll\RtlCompareMemory", "ptr", this.sbits, "ptr", this.prev, "uptr", n, "uptr") = n)
            return (this.reg := px "|" py "|" ww "|" wh "|" aj, false)
        DllCall("RtlMoveMemory", "ptr", this.prev, "ptr", this.sbits, "uptr", n), this.kPrev := k
        this.Desenfoca(sw, sh, Round(Tema.escarcha / 100 * 24))
        ; agranda lo chico sobre el fondo, con saturación y tinte
        mw := this.mon[3], mh := this.mon[4]
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", mw, "int", mh, "int", mw * 4, "int", 0xE200B, "ptr", this.hbits, "ptr*", &dst := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", dst, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 1)
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", sw, "int", sh, "int", this.sAw * 4, "int", 0x22009, "ptr", this.sbits, "ptr*", &src := 0)
        at := this.Matriz()
        dx := x0 - mx, dy := y0 - my
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", src, "float", dx, "float", dy, "float", rw, "float", rh
            , "float", 0, "float", 0, "float", sw, "float", sh, "int", 2, "ptr", at, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 0)
        d := Tema.P.oscuro, sx := rw / sw, sy := rh / sh     ; píxeles de pantalla por píxel chico
        ; refracción: en los bordes se ve lo que hay un poco más afuera, como a través de un vidrio grueso
        if (!todo && Tema.refraccion > 0 && !(Tema.refMax && DllCall("IsZoomed", "ptr", App.hwnd))) {
            b := Round((5 + Tema.refraccion / 100 * 17) * Gfx.esc), e := 1 + Tema.refraccion / 100 * 2.5, wx := px - x0, wy := py - y0
            DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 1)
            for q in [[wx, wy, b, wh, wx - b * (e - 1), wy, b * e, wh], [wx + ww - b, wy, b, wh, wx + ww - b, wy, b * e, wh]
                , [wx, wy, ww, b, wx, wy - b * (e - 1), ww, b * e], [wx, wy + wh - b, ww, b, wx, wy + wh - b, ww, b * e]]
                DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", src, "float", q[1] + dx, "float", q[2] + dy, "float", q[3], "float", q[4]
                    , "float", q[5] / sx, "float", q[6] / sy, "float", q[7] / sx, "float", q[8] / sy, "int", 2, "ptr", at, "ptr", 0, "ptr", 0)
            DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 0)
            a := Round(Tema.refraccion / 100 * (d ? 70 : 110)) << 24 | 0xFFFFFF
            for q in [[wx, wy, b, wh, 0, a, 0], [wx + ww - b, wy, b, wh, 0, 0, a], [wx, wy, ww, b, 1, a, 0], [wx, wy + wh - b, ww, b, 1, 0, a]] {
                DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", Gfx.RectF(q[1] + dx - 1, q[2] + dy - 1, q[3] + 2, q[4] + 2), "uint", q[6], "uint", q[7], "int", q[5], "int", 0, "ptr*", &br := 0)
                DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", br, "float", q[1] + dx, "float", q[2] + dy, "float", q[3], "float", q[4])
                DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
            }
        }
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", at), DllCall("gdiplus\GdipDisposeImage", "ptr", src)
        DllCall("gdiplus\GdipFlush", "ptr", g, "int", 1), DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", dst)
        DllCall("GdiFlush")
        this.reg := px "|" py "|" ww "|" wh "|" aj
        return true
    }
    ; Desenfoque parejo con GDI puro (anda igual en cualquier equipo): cada pasada promedia
    ; la imagen con una copia corrida 1, 2, 4, 8… píxeles, para un lado y para el otro.
    ; Juntas dan una campana suave, sin cuadraditos.
    static Desenfoca(w, h, r) {
        a := this.sdc, c := this.tdc, s := 1
        while (s <= r && s < w && s < h) {
            for q in [[0, 0, s, 0], [s, 0, 0, 0], [0, 0, 0, s], [0, s, 0, 0]] {      ; derecha, izquierda, abajo, arriba
                hz := A_Index <= 2
                DllCall("BitBlt", "ptr", c, "int", 0, "int", 0, "int", w, "int", h, "ptr", a, "int", 0, "int", 0, "uint", 0xCC0020)
                DllCall("gdi32\GdiAlphaBlend", "ptr", a, "int", q[1], "int", q[2], "int", w - (hz ? s : 0), "int", h - (hz ? 0 : s)
                    , "ptr", c, "int", q[3], "int", q[4], "int", w - (hz ? s : 0), "int", h - (hz ? 0 : s), "uint", 0x800000)
            }
            s *= 2
        }
        DllCall("GdiFlush")
    }
    ; saturación y tinte en una sola matriz de color: sale = k · (saturado) + (1 − k) · tono
    static Matriz() {
        s := Tema.saturacion / 100 * 2, d := Tema.P.oscuro
        k := 1 - Tema.tinte / 100 * (d ? 0.85 : 0.9)
        tn := d ? (Tema.tono = "Grafito" ? 0x202226 : 0x1C1C1C) : 0xF3F3F3
        T := [(tn >> 16 & 255) / 255, (tn >> 8 & 255) / 255, (tn & 255) / 255], L := [0.2126, 0.7152, 0.0722]
        m := Buffer(100, 0)
        loop 3 {
            i := A_Index
            loop 3
                NumPut("float", k * ((1 - s) * L[i] + (A_Index = i ? s : 0)), m, ((i - 1) * 5 + A_Index - 1) * 4)
        }
        loop 3
            NumPut("float", (1 - k) * T[A_Index], m, (20 + A_Index - 1) * 4)
        NumPut("float", 1, m, 23 * 4)                       ; opaco siempre
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &a := 0)
        DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", a, "int", 3, "uint", 0, "int", 0)
        DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "ptr", a, "int", 0, "int", 1, "ptr", m, "ptr", 0, "int", 0)
        return a
    }

}

; ══════════════════════════ CAMPOS CHICOS ═════════════════════════════
class Ed {
    __New(t := "", calc := false) {
        this.t := t, this.c := StrLen(t), this.a := this.c, this.calc := calc
        this.des := 0, this.ox := 0, this.tam := 15, this.f := "n", this.undo := []
    }
    Pon(t) {
        this.Guarda()
        this.t := t, this.c := this.a := StrLen(t)
    }
    Guarda() {
        if (!this.undo.Length || this.undo[-1] !== this.t)
            this.undo.Push(this.t)
        if (this.undo.Length > 60)
            this.undo.RemoveAt(1)
    }
    Deshace() {
        while this.undo.Length {
            t := this.undo.Pop()
            if (t !== this.t) {
                this.t := t, this.c := this.a := StrLen(t)
                return
            }
        }
    }
    Sel => SubStr(this.t, Min(this.a, this.c) + 1, Abs(this.a - this.c))
    Izq => SubStr(this.t, 1, this.c)
    Quita() {
        if (this.a = this.c)
            return false
        i := Min(this.a, this.c), f := Max(this.a, this.c)
        this.t := SubStr(this.t, 1, i) SubStr(this.t, f + 1), this.c := this.a := i
        return true
    }
    Mete(s) {
        this.Guarda(), this.Quita()
        this.t := SubStr(this.t, 1, this.c) s SubStr(this.t, this.c + 1)
        this.c += StrLen(s), this.a := this.c
    }
    Pieza() => this.c > 1 && (NumGet(StrPtr(this.t), (this.c - 2) * 2, "ushort") & 0xFC00) = 0xD800 ? 2 : this.c > 0 ? 1 : 0
    Atras() {
        this.Guarda()
        if !this.Quita() {
            n := this.Pieza()
            this.t := SubStr(this.t, 1, this.c - n) SubStr(this.t, this.c + 1), this.c -= n, this.a := this.c
        }
    }
    Supr() {
        this.Guarda()
        if !this.Quita()
            this.t := SubStr(this.t, 1, this.c) SubStr(this.t, this.c + 2)
    }
    Mueve(p, may) {
        p := Max(0, Min(StrLen(this.t), p)), d := p > this.c ? 1 : -1       ; sin quedar en medio de un emoji
        this.c := p && p < StrLen(this.t) && (NumGet(StrPtr(this.t), p * 2, "ushort") & 0xFC00) = 0xDC00 ? p + d : p
        if !may
            this.a := this.c
    }
    PosDe(x) {                                              ; índice del texto bajo el mouse
        x -= this.ox, prev := 0
        loop StrLen(this.t) {
            w := Gfx.MideC(SubStr(this.t, 1, A_Index), this.tam, this.f)
            if (x < (prev + w) / 2)
                return A_Index - 1
            prev := w
        }
        return StrLen(this.t)
    }
    Dibuja(x, y, w, h, tam, f, col, der, foco) {
        P := Tema.P
        this.tam := tam, this.f := f
        tot := Gfx.MideC(this.t, tam, f), xc := Gfx.MideC(this.Izq, tam, f)
        if (tot <= w - 2)
            ox := der ? x + w - tot - 2 : x
        else {
            this.des := Max(xc - w + 4, Min(this.des, xc))
            this.des := Max(0, Min(this.des, tot - w + 4)), ox := x - this.des
        }
        this.ox := ox
        App.Clip(x - 1, y, w + 2, h)
        if (foco && this.a != this.c) {
            xa := Gfx.MideC(SubStr(this.t, 1, this.a), tam, f)
            Gfx.Caja(ox + Min(xa, xc), y + h / 2 - tam * 0.7, Abs(xa - xc), tam * 1.4, 3, P.acSel)
        }
        Gfx.TextoC(this.t, ox, y, tot + 20, h, tam, col, 0, f)
        if (foco && App.parpadeo && this.a = this.c)
            Gfx.Linea(ox + xc + 0.5, y + h / 2 - tam * 0.62, ox + xc + 0.5, y + h / 2 + tam * 0.62, P.acento, 1.5)
        App.ClipFin()
    }
}

; ══════════════════════════ UNA HOJA (PESTAÑA) ════════════════════════
class Hoja {
    static sig := 0
    __New(nom := "Sin título", md := false) {
        this.id := ++Hoja.sig, this.nom := nom, this.ruta := "", this.cod := "UTF-8", this.eol := "CRLF", this.md := md
        this.mod := false, this.guardado := "", this.ver := 0, this.txtVer := -1, this.txt := "", this.minVer := -1
        this.fecha := "", this.peso := 0, this.bin := false, this.borr := false, this.tirar := false, this.lin := {ver: -1, cp: 0, n: 0}
        this.sin := App.simbolos, this.asp := 0, this.orig := Map(), this.pend := false, this.cua := [], this.finT := false, this.origT := Map(), this.tit := nom, this.cl := 0, this.todo := true, this.sA := 0, this.sB := 0, this.estT := "", this.estA := [-1, -1], this.largoP := 0, this.Crea()
    }
    Crea() {
        this.gc := App.gui.Add("Custom", "ClassRICHEDIT50W x0 y0 w" Max(200, Round(App.zw * Gfx.esc)) " h" Max(100, Round(App.zh * Gfx.esc)) " Hidden -Tabstop -Border -E0x200 +0x40000000 +0x11C4")   ; varias líneas, sin barra propia, conserva la selección
        this.h := this.gc.Hwnd, this.tom := 0
        this.S(0x459, (this.md ? 2 : 1) | 8)                ; con formato o solo texto, y varios niveles de deshacer
        this.S(0x435, 0, 0x7FFFFFFE), this.S(0x452, 500)    ; sin límite de tamaño · 500 pasos de deshacer
        this.S(0x445, 0, 0x80001)                           ; avisa cambios de texto y de selección
        this.gc.OnNotify(0x702, (*) => App.CambioSel(this))
        try DllCall("ole32\RevokeDragDrop", "ptr", this.h)  ; los archivos que se sueltan los abre la ventana
        if this.md
            try {
                this.S(0x43C, 0, (p := Buffer(8, 0)).Ptr), q := NumGet(p, "ptr")
                this.tom := ComObjQuery(q, "{8CC497C0-A1DF-11CE-8098-00AA0047BE5D}"), ObjRelease(q)
            }
        this.Viste(), this.PonAjuste()
    }
    Deshacer(si) {                                          ; pausa la lista de deshacer mientras se da formato
        if this.tom
            try ComCall(22, this.tom, "int", si ? -9999994 : -9999995, "int*", &n := 0, "int")
    }
    ; pasa la pestaña de texto simple a Markdown o al revés, sin tocar el contenido
    PonMd(si) {
        if (this.md = si)
            return
        tx := this.Origen(), q := this.Sel, f := this.S(0xCE), v := this.h, vis := App.H.h = v
        if vis
            App.H := {h: 0}
        this.md := si, this.DeleteProp("colg"), this.tom := 0, this.Crea(), this.Pon(tx), this.PonSel(q[1], q[2], false), this.S(0xB6, 0, f - this.S(0xCE))
        DllCall("ShowWindow", "ptr", v, "int", 0), DllCall("DestroyWindow", "ptr", v)
    }
    S(m, w := 0, l := 0) => DllCall("SendMessageW", "ptr", this.h, "uint", m, "ptr", w, "ptr", l, "ptr")
    ; ── Aspecto ──
    Viste() {
        re := this.Rico && this.asp && this.Largo() ? this.Origen() : "", q := re = "" ? 0 : this.Sel
        if this.Rico
            this.asp := Rico.Aspecto()
        P := Tema.P, cf := Buffer(116, 0), c := P.oscuro ? 0xEDEDED : 0x1B1B1B
        r := Buffer(4), dc := DllCall("GetDC", "ptr", 0, "ptr"), sis := DllCall("GetDeviceCaps", "ptr", dc, "int", 90), DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        NumPut("uint", 116, "uint", 0xE8000003, "uint", 0, "int", Round(App.tamF * 20 * App.dpi / sis), "int", 0, "uint", c, "uchar", 1, cf)
        StrPut(SubStr(App.fuente, 1, 31), cf.Ptr + 26, 32, "UTF-16")
        m := this.S(0x445, 0, 0), mo := this.S(0xB8)
        this.S(0x443, 0, this.Bgr(P.hoja))
        this.Deshacer(false), this.S(0x444, 0, cf.Ptr), this.S(0x444, 4, cf.Ptr), this.Deshacer(true)
        tb := Buffer(4), NumPut("uint", App.tabN * 4, tb), this.S(0xCB, 1, tb.Ptr)
        this.S(0x4E1, App.zoomT, 100), this.S(0xB9, mo), this.S(0x445, 0, m)
        if (this.md && this.sin)
            Md.Todo(this)
        else if (re != "")
            f := this.S(0xCE), this.Pon(re), this.PonSel(Min(this.Largo(), q[1]), Min(this.Largo(), q[2]), false), this.S(0xB6, 0, f - this.S(0xCE)), this.S(0xB9, mo)
        DllCall("InvalidateRect", "ptr", this.h, "ptr", 0, "int", 1)
    }
    Bgr(c) => (c & 255) << 16 | c & 0xFF00 | c >> 16 & 255
    PonAjuste() => this.S(0x448, 0, App.ajuste ? 0 : 1)
    ; ── Texto. Cada salto de línea ocupa un solo carácter (`r) ──
    Largo() {
        b := Buffer(8), NumPut("uint", 8, "uint", 1200, b)
        return this.S(0x45F, b.Ptr)
    }
    Texto {
        get {
            if (this.txtVer != this.ver) {
                n := this.Largo(), b := Buffer(n * 2 + 4, 0), g := Buffer(32, 0), NumPut("uint", b.Size, "uint", 0, "uint", 1200, g)
                n := this.S(0x45E, g.Ptr, b.Ptr), this.txt := StrGet(b, n, "UTF-16"), this.txtVer := this.ver
            }
            return this.txt
        }
    }
    Minus {
        get {
            if (this.minVer != this.ver)
                this.minT := StrLower(this.Texto), this.minVer := this.ver
            return this.minT
        }
    }
    Rango(a, b) {
        if (b <= a)
            return ""
        bu := Buffer((b - a) * 2 + 4, 0), g := Buffer(16, 0), NumPut("int", a, "int", b, "ptr", bu.Ptr, g)
        n := this.S(0x44B, 0, g.Ptr)
        return StrGet(bu, n, "UTF-16")
    }
    ; carga un texto nuevo sin dejar rastro en deshacer. Devuelve si quedó idéntico
    Pon(t) {
        t := StrReplace(StrReplace(t, "`r`n", "`r"), "`n", "`r")
        if this.Rico {
            m := this.S(0x445, 0, 0), Rico.Carga(this, t), this.S(0xCD), this.S(0xB9, 0), this.S(0x445, 0, m), this.ver++, this.largoP := this.Largo()
            return Rico.Fuente(this) == t && this.Texto == Rico.Junto(this)
        }
        m := this.S(0x445, 0, 0), rtf := SubStr(t, 1, 5) = "{\rtf" || SubStr(t, 1, 5) = "{urtf"
        s := (rtf ? " " : "") t                             ; un texto que empieza así se tomaría como formato
        DllCall("SendMessageW", "ptr", this.h, "uint", 0x0C, "ptr", 0, "wstr", s)
        if rtf
            this.PonSel(0, 1), this.Mete("", false)
        this.S(0xCD), this.S(0xB9, 0), this.ver++
        if (this.md && this.sin)
            Md.Todo(this), this.S(0xCD)
        this.S(0x445, 0, m), this.largoP := this.Largo()
        return this.Texto == t
    }
    Sel {
        get {
            b := Buffer(8), this.S(0x434, 0, b.Ptr)
            n := this.Largo()
            return [Min(n, NumGet(b, 0, "int")), Min(n, NumGet(b, 4, "int"))]
        }
    }
    PonSel(a, b := "", ver := true) {
        q := Buffer(8), NumPut("int", a, "int", b = "" ? a : b, q), this.S(0x437, 0, q.Ptr)
        if ver
            this.S(0xB7)
    }
    Mete(s, deshacer := true) {
        v := this.ver, DllCall("SendMessageW", "ptr", this.h, "uint", 0xC2, "ptr", deshacer, "wstr", s)
        if (v = this.ver && deshacer)
            App.Cambio(this)
    }
    ; nombre que se muestra: el del archivo o, si todavía no se guardó, el primer renglón escrito
    Titulo() {
        v := this.tit, this.tit := this.nom
        if (this.ruta = "" && InStr(this.nom, "Sin título") = 1) {
            s := this.Rango(0, Min(this.Largo(), 400))
            for l in StrSplit(this.Rico ? Rico.Visto(Sano(s)) : Sano(s), "`r") {
                l := Trim(RegExReplace(this.Rico ? RegExReplace(l, Rico.rePre) : this.md ? Md.Pelado(l) : l, "[\s─]+", " "))
                if (l != "") {
                    this.tit := StrLen(l) > 40 ? RTrim(Sano(SubStr(l, 1, 40))) "…" : l
                    break
                }
            }
        }
        return !(v == this.tit)
    }
    ; frena y reanuda el dibujo del editor. Si mientras tanto se ocultó, reanudar no lo vuelve a mostrar
    Dibujo(si) {
        if !si
            return (this.rd := DllCall("IsWindowVisible", "ptr", this.h)) ? this.S(0x0B, 0) : 0
        if this.rd
            this.S(0x0B, 1), App.H.h != this.h ? DllCall("ShowWindow", "ptr", this.h, "int", 0) : 0
        this.rd := 0
    }
    Rico => this.md && !this.sin                            ; ¿se ve con formato?
    ; lo que va al archivo: en la vista con formato se arma el Markdown
    Origen() {
        tx := this.Fresco()
        return this.Rico ? Rico.Fuente(this) : tx
    }
    ; para guardar se vuelve a leer siempre del editor, nunca de la copia en memoria
    Fresco() {
        this.txtVer := -1
        return this.Texto
    }
    ; cuántos saltos de línea hay antes de una posición (recuerda la última cuenta)
    Saltos(cp) {
        q := this.lin
        if (q.ver != this.ver)
            q := {ver: this.ver, cp: 0, n: 0}
        if (cp != q.cp) {
            StrReplace(this.Rango(Min(cp, q.cp), Max(cp, q.cp)), "`r", "", , &n)
            q := {ver: this.ver, cp: cp, n: cp > q.cp ? q.n + n : q.n - n}
        }
        this.lin := q
        return q.n
    }
    Inicio(cp) {                                            ; dónde empieza la línea que contiene cp
        while cp > 0 {
            a := Max(0, cp - 512), s := this.Rango(a, cp)
            if (p := InStr(s, "`r", , -1))
                return a + p
            cp := a
        }
        return 0
    }
    Fin(cp) {                                               ; dónde termina, sin contar el salto
        n := this.Largo()
        while cp < n {
            b := Min(n, cp + 512)
            if (p := InStr(this.Rango(cp, b), "`r"))
                return cp + p - 1
            cp := b
        }
        return n
    }
    Y(cp) {
        b := Buffer(8, 0), this.S(0xD6, b.Ptr, cp)
        return NumGet(b, 4, "int")
    }
    Vacia => this.Largo() = 0
}

; ══════════════════════════ ARCHIVOS ══════════════════════════════════
class Arch {
    static cods := ["UTF-8", "UTF-8 con BOM", "UTF-16 LE", "UTF-16 BE", "ANSI"], eols := ["CRLF", "LF", "CR"]
    static nomE := Map("CRLF", "Windows (CRLF)", "LF", "Unix (LF)", "CR", "Mac clásico (CR)")
    ; lee un archivo y detecta la codificación. fuerza: usa esa en vez de adivinar
    static Lee(ruta, fuerza := "") {
        f := FileOpen(ruta, "r-d", "UTF-8-RAW")
        if !f
            throw OSError()
        n := f.Length
        if (n > 100 * 1048576)
            f.Close(), App.Falla("El archivo pesa más de 100 MB. Es demasiado grande para abrirlo acá.")
        b := Buffer(n + 4, 0), f.Pos := 0, n := n ? f.RawRead(b, n) : 0, f.Close()
        return this.Decodifica(b, n, fuerza)
    }
    static Decodifica(b, n, fuerza := "") {
        U := (i) => i < n ? NumGet(b, i, "uchar") : -1
        cod := "", sal := 0, bin := false
        if (U(0) = 0xEF && U(1) = 0xBB && U(2) = 0xBF)
            cod := "UTF-8 con BOM", sal := 3
        else if (U(0) = 0xFF && U(1) = 0xFE)
            cod := "UTF-16 LE", sal := 2
        else if (U(0) = 0xFE && U(1) = 0xFF)
            cod := "UTF-16 BE", sal := 2
        if (fuerza != "" && fuerza != cod)
            sal := (cod = "UTF-8 con BOM" && fuerza = "UTF-8") ? 3 : 0, cod := fuerza
        if (cod = "") {
            m := Min(n, 4096), par := 0, imp := 0
            loop m
                if !NumGet(b, A_Index - 1, "uchar")
                    (A_Index & 1) ? par++ : imp++
            if (!Mod(n, 2) && imp > m * 0.2 && par < m * 0.02)
                cod := "UTF-16 LE"
            else if (!Mod(n, 2) && par > m * 0.2 && imp < m * 0.02)
                cod := "UTF-16 BE"
        }
        if (cod = "")
            cod := !n || DllCall("MultiByteToWideChar", "uint", 65001, "uint", 8, "ptr", b, "int", n, "ptr", 0, "int", 0) ? "UTF-8" : "ANSI"
        if InStr(cod, "UTF-16") {
            c := (n - sal) // 2, bin := Mod(n - sal, 2)
            if (cod = "UTF-16 BE")
                this.Gira(b.Ptr + sal, c)
            w := Buffer(c * 2 + 2, 0), DllCall("RtlMoveMemory", "ptr", w, "ptr", b.Ptr + sal, "ptr", c * 2)
        } else {
            cp := cod = "ANSI" ? 0 : 65001
            c := n > sal ? DllCall("MultiByteToWideChar", "uint", cp, "uint", 0, "ptr", b.Ptr + sal, "int", n - sal, "ptr", 0, "int", 0) : 0
            w := Buffer(c * 2 + 2, 0)
            if c
                DllCall("MultiByteToWideChar", "uint", cp, "uint", 0, "ptr", b.Ptr + sal, "int", n - sal, "ptr", w, "int", c)
            if (fuerza != "" && cp && c && !DllCall("MultiByteToWideChar", "uint", cp, "uint", 8, "ptr", b.Ptr + sal, "int", n - sal, "ptr", 0, "int", 0))
                bin := true                                 ; se forzó UTF-8 en algo que no lo es: guardar encima perdería datos
        }
        ; los caracteres nulos cortarían el texto: se muestran como espacios y no se deja guardar encima
        i := 0
        while i < c && (l := DllCall("msvcrt\wcslen", "ptr", w.Ptr + i * 2, "cdecl ptr")) < c - i
            i += l, NumPut("ushort", 32, w, i * 2), i++, bin := true
        t := c ? StrGet(w, c, "UTF-16") : ""
        StrReplace(t, "`r`n", "", , &a), StrReplace(t, "`n", "", , &l), StrReplace(t, "`r", "", , &r), l -= a, r -= a
        eol := !(a + l + r) ? "CRLF" : a >= l && a >= r ? "CRLF" : l >= r ? "LF" : "CR"
        return {t: t, cod: cod, eol: eol, bin: bin, mixto: (a > 0) + (l > 0) + (r > 0) > 1}
    }
    static Gira(p, c) {                                     ; invierte los dos bytes de cada carácter
        loop c // 1 {
            q := p + (A_Index - 1) * 2, v := NumGet(q, "ushort"), NumPut("ushort", (v & 255) << 8 | v >> 8, q)
        }
    }
    ; convierte a bytes. perdida: algún carácter no existe en esa codificación
    static Codifica(t, cod, eol, &perdida) {
        perdida := false
        if (eol != "CR")
            t := StrReplace(t, "`r", eol = "LF" ? "`n" : "`r`n")
        n := StrLen(t)
        if InStr(cod, "UTF-16") {
            b := Buffer(n * 2 + 2), NumPut("ushort", 0xFEFF, b)
            if n
                DllCall("RtlMoveMemory", "ptr", b.Ptr + 2, "ptr", StrPtr(t), "ptr", n * 2)
            if (cod = "UTF-16 BE")
                this.Gira(b.Ptr, n + 1)
            return b
        }
        s := cod = "UTF-8 con BOM" ? 3 : 0, cp := cod = "ANSI" ? 0 : 65001
        c := n ? DllCall("WideCharToMultiByte", "uint", cp, "uint", 0, "ptr", StrPtr(t), "int", n, "ptr", 0, "int", 0, "ptr", 0, "ptr", 0) : 0
        b := Buffer(c + s)
        if s
            NumPut("uchar", 0xEF, "uchar", 0xBB, "uchar", 0xBF, b)
        if c {
            if cp
                DllCall("WideCharToMultiByte", "uint", cp, "uint", 0, "ptr", StrPtr(t), "int", n, "ptr", b.Ptr + s, "int", c, "ptr", 0, "ptr", 0)
            else {                                          ; 0x400: no cambia letras por otras «parecidas»
                c := DllCall("WideCharToMultiByte", "uint", 0, "uint", 0x400, "ptr", StrPtr(t), "int", n, "ptr", b, "int", c, "ptr", 0, "int*", &u := 0)
                perdida := u != 0
            }
        }
        return b
    }
    static Escribe(ruta, b) {
        f := FileOpen(ruta, "w-w", "UTF-8-RAW")
        if !f
            throw OSError()
        n := b.Size ? f.RawWrite(b) : 0, f.Close()
        if (n != b.Size)
            App.Falla("No se pudo escribir el archivo completo. ¿Queda espacio en el disco?")
    }
    static Segura(ruta, t) {                                ; para borradores: escribe aparte y recién después reemplaza
        b := this.Codifica(t, "UTF-8", "CR", &p), this.Escribe(ruta ".nuevo", b), FileMove(ruta ".nuevo", ruta, 1)
    }
}

; ══════════════════════════ MARKDOWN ══════════════════════════════════
; El texto del editor es siempre el Markdown tal cual se guarda. El formato es solo cómo se ve:
; los símbolos (**, #, ~~…) se ocultan, salvo en la línea donde está el cursor.
class Md {
    static alt := [1.9, 1.55, 1.3, 1.15, 1.05, 1.0]
    static Colores(P) {
        B := (c) => (c & 255) << 16 | c & 0xFF00 | c >> 16 & 255
        return P.oscuro ? {tx: 0xEDEDED, dim: 0x7E7E7E, ac: B(P.acento), cita: 0xB4B4B4, cod: 0x8FC1F0, fon: 0x37332E} : {tx: 0x1B1B1B, dim: 0x9A9A9A, ac: B(P.acento), cita: 0x5A5A5A, cod: 0x23409A, fon: 0xF0EDEA}
    }
    ; o: {S, tam (twips), fuente, simb, col}. Da formato a las líneas entre a y b del texto tx. ia, ib: línea activa
    static Estilo(o, &tx, a, b, ia := -1, ib := -1) {
        S := o.S, c := o.col, cf := Buffer(116, 0), q := Buffer(8), NumPut("uint", 116, cf)
        F(i, n, mas, ef, alto := 0, color := 0, cara := "", fon := 0) {
            NumPut("int", i, "int", i + n, q), S.Call(0x437, 0, q.Ptr)
            NumPut("uint", mas, "uint", ef, "int", alto, "int", 0, "uint", color, "uchar", 1, cf, 4)
            if (cara != "")
                StrPut(SubStr(cara, 1, 31), cf.Ptr + 26, 32, "UTF-16")
            NumPut("uint", fon, cf, 96), S.Call(0x444, 1, cf.Ptr)
        }
        COL := 0x40000000, TAM := 0x80000000, CARA := 0x20000000, FON := 0x04000000, OCU := 0x100
        F(a, b - a, TAM | COL | CARA | FON | OCU | 0xF, FON, o.tam, c.tx, o.fuente)
        StrReplace(RegExReplace("`r" SubStr(tx, 1, a), "\r[ \t]*(``````|~~~)", Chr(1)), Chr(1), "", , &k), cerca := k & 1
        i := a
        while i <= b {
            j := InStr(tx, "`r", , i + 1), j := j && j - 1 <= b ? j - 1 : b, l := SubStr(tx, i + 1, j - i), n := StrLen(l), act := o.simb || i = ia
            simb(p, m) => F(i + p, m, act ? COL : COL | OCU, act ? 0 : OCU, 0, c.dim)
            if RegExMatch(l, "^\s*(``````|~~~)")
                F(i, n, COL | CARA, 0, 0, c.dim, "Consolas"), cerca := !cerca
            else if cerca
                (n) ? F(i, n, COL | CARA, 0, 0, c.cod, "Consolas") : 0
            else if n {
                en := 0
                if RegExMatch(l, "^(#{1,6})[ \t]+", &m)
                    F(i, n, TAM | 1, 1, Round(o.tam * this.alt[m.Len[1]])), simb(0, m.Len), en := m.Len
                else if RegExMatch(l, "^\s*(?:(?:-\s*){3,}|(?:\*\s*){3,}|(?:_\s*){3,})$")
                    F(i, n, COL, 0, 0, c.dim), en := n
                else if RegExMatch(l, "^\s*\|.*\|\s*$")
                    F(i, n, CARA, 0, 0, 0, "Consolas"), this.Cada(l, "\|", (p, g) => F(i + p, 1, COL, 0, 0, c.dim)), (RegExMatch(l, "^[\s|:\-]+$") ? (F(i, n, COL, 0, 0, c.dim), en := n) : 0)
                else {
                    if RegExMatch(l, "^\s*(?:>\s?)+", &m)
                        F(i, n, COL | 2, 2, 0, c.cita), F(i, m.Len, COL | 1, 1, 0, c.ac), en := m.Len
                    if RegExMatch(l, "^(\s*)([-*+]|\d{1,9}[.)])([ \t]+)(\[[ xX]\][ \t])?", &m, en + 1) {
                        F(i + m.Pos[2] - 1, m.Len[2], COL | 1, 1, 0, c.ac)
                        if m.Len[4] {
                            F(i + m.Pos[4] - 1, 3, COL | CARA | 1, 1, 0, c.ac, "Consolas")
                            if (SubStr(m[4], 2, 1) != " " && n > m.Len)
                                F(i + m.Pos + m.Len - 1, n - m.Pos - m.Len + 1, COL | 8, 8, 0, c.dim)
                        }
                        en := m.Pos + m.Len - 1
                    }
                }
                if (en < n && RegExMatch(l, "[``*_~\[<]|https?:")) {
                    x := l                                  ; en x se van tapando los tramos ya resueltos, sin mover posiciones
                    Tapa(p, m) => x := SubStr(x, 1, p) StrReplace(Format("{:" m "}", ""), " ", Chr(1)) SubStr(x, p + m + 1)
                    this.Cada(x, "(``+)([^``](?:.*?[^``])?)\1(?!``)", (p, g) => (F(i + p, g.Len, COL | CARA | FON, 0, 0, c.cod, "Consolas", c.fon), simb(p, g.Len[1]), simb(p + g.Len - g.Len[1], g.Len[1]), Tapa(p, g.Len)), en)
                    this.Cada(x, "!?\[([^\[\]]*)\]\(([^()\s]*(?:\([^()]*\))?[^()]*)\)", (p, g) => (z := InStr(g[0], "["), F(i + p + z, g.Len[1], COL | 4, 4, 0, c.ac), simb(p, z), simb(p + z + g.Len[1], g.Len - z - g.Len[1]), Tapa(p, z), Tapa(p + z + g.Len[1], g.Len - z - g.Len[1])), en)
                    this.Cada(x, "https?://[^\s<>()\x01]+", (p, g) => (F(i + p, g.Len, COL | 4, 4, 0, c.ac), Tapa(p, g.Len)), en)
                    this.Cada(x, "(\*\*|__)(?=\S)(.+?)(?<=\S)\1(?!\*)", (p, g) => (g[1] = "__" && !this.Suelto(x, p, g.Len) ? 0 : (F(i + p, g.Len, 1, 1), simb(p, 2), simb(p + g.Len - 2, 2), Tapa(p, 2), Tapa(p + g.Len - 2, 2))), en)
                    this.Cada(x, "~~(?=\S)(.+?)(?<=\S)~~", (p, g) => (F(i + p, g.Len, 8, 8), simb(p, 2), simb(p + g.Len - 2, 2), Tapa(p, 2), Tapa(p + g.Len - 2, 2)), en)
                    this.Cada(x, "([*_])(?![\s*_])([^*_]*?[^\s*_])\1", (p, g) => (g[1] = "_" && !this.Suelto(x, p, g.Len) ? 0 : (F(i + p, g.Len, 2, 2), simb(p, 1), simb(p + g.Len - 1, 1))), en)
                }
            }
            i := j + 1
        }
    }
    static Cada(s, pat, fn, desde := 0) {
        p := desde + 1
        while (p := RegExMatch(s, pat, &g, p))
            fn(p - 1, g), p += Max(1, g.Len)
    }
    static Suelto(x, p, n) => !(p && RegExMatch(Sano(SubStr(x, p, 1)), "\w")) && !RegExMatch(Sano(SubStr(x, p + n + 1, 1)), "\w")   ; nombre_de_archivo no es cursiva
    ; ── Sobre una pestaña ──
    static Obj(t) {
        dc := DllCall("GetDC", "ptr", 0, "ptr"), sis := DllCall("GetDeviceCaps", "ptr", dc, "int", 90), DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        return {S: ObjBindMethod(t, "S"), tam: Round(App.tamF * 20 * App.dpi / sis), fuente: App.fuente, simb: App.simbolos, col: this.Colores(Tema.P)}
    }
    static Todo(t) {
        t.estT := "", t.estA := [-1, -1], this.Al(t, true)
    }
    ; actualiza el formato de lo que cambió y de la línea del cursor
    static Al(t, todo := false) {
        if !t.md
            return
        q := t.Sel
        if (q[1] != q[2] && !todo && t.estT == t.Texto)     ; mientras se selecciona no se toca nada
            return
        tx := t.Texto, n := StrLen(tx), ia := t.Inicio(q[2]), ib := t.Fin(q[2]), z := []
        if todo
            z.Push([0, n])
        else {
            v := t.estT
            if !(v == tx) {
                m := Min(n, StrLen(v)), a := this.Igual(&tx, &v, m, true), b := this.Igual(&tx, &v, m - a, false)
                ini := t.Inicio(a), fin := t.Fin(Max(a, n - b))
                if (InStr(x := SubStr(v, Max(1, ini - 2), StrLen(v) - b - ini + 6) "`r" SubStr(tx, ini + 1, fin - ini), "``````") || InStr(x, "~~~"))
                    fin := n                                ; se tocó un bloque de código: cambia todo lo que sigue
                z.Push([ini, fin]), d := n - StrLen(v)
                if (t.estA[1] > a)
                    t.estA := [t.estA[1] + d, t.estA[2] + d]
            }
            if (t.estA[1] != ia) {
                if (t.estA[1] >= 0 && t.estA[1] <= n)
                    x := t.Inicio(t.estA[1]), z.Push([x, t.Fin(x)])
                z.Push([ia, ib])
            }
        }
        t.estT := tx, t.estA := [ia, ib]
        if !z.Length
            return
        this.Quieto(t, () => this.Varias(t, z, ia, ib))
    }
    static Varias(t, z, ia, ib) {
        o := this.Obj(t), tx := t.Texto
        for r in z
            this.Estilo(o, &tx, r[1], r[2], ia, ib)
    }
    ; cambia el formato sin que se vea el proceso, sin mover nada y sin ensuciar Deshacer
    static Quieto(t, fn) {
        cr := A_IsCritical, Critical()
        q := Buffer(8), t.S(0x434, 0, q.Ptr), p := Buffer(8), t.S(0x4DD, 0, p.Ptr), m := t.S(0x445, 0, 0), mo := t.S(0xB8)
        t.Dibujo(false)
        t.Deshacer(false)
        try fn()
        finally {
            t.S(0x437, 0, q.Ptr), t.S(0x4DE, 0, p.Ptr), t.Deshacer(true), t.S(0xB9, mo), t.S(0x445, 0, m)
            t.Dibujo(true)
            DllCall("InvalidateRect", "ptr", t.h, "ptr", 0, "int", 1), Critical(cr ? cr : "Off")
        }
    }
    static Igual(&x, &y, m, izq) {                          ; cuántos caracteres coinciden desde el principio o desde el final
        a := 0, lx := StrLen(x), ly := StrLen(y)
        while (a < m) {
            k := m - a
            while (k > 0 && !(izq ? SubStr(x, a + 1, k) == SubStr(y, a + 1, k) : SubStr(x, lx - a - k + 1, k) == SubStr(y, ly - a - k + 1, k)))
                k //= 2
            if !k
                break
            a += k
        }
        return a
    }
    ; ── Acciones de la barra ──
    static Envuelve(s) {                                    ; pone o saca **, *, ~~ o ` alrededor de lo seleccionado
        t := App.Doc, q := t.Sel, n := StrLen(s), a := q[1], b := q[2]
        if (a = b) {                                        ; sin selección: la palabra del cursor, o el par vacío para escribir adentro
            i := t.Inicio(a), l := t.Rango(i, t.Fin(a)), p := a - i
            iz := RegExMatch(SubStr(l, 1, p), "[\w\x{C0}-\x{17F}]+$", &g) ? g.Len : 0, de := RegExMatch(SubStr(l, p + 1), "^[\w\x{C0}-\x{17F}]+", &g) ? g.Len : 0
            if !(iz && de) {
                if (t.Rango(a - n, a) == s && t.Rango(a, a + n) == s)
                    return App.Cambia(t, a - n, a + n, "", a - n, a - n)
                return App.Cambia(t, a, a, s s, a + n, a + n)
            }
            a -= iz, b += de
        }
        x := t.Rango(a, b), x2 := RTrim(x, " `t`r"), b -= StrLen(x) - StrLen(x2), x := LTrim(x2, " `t`r"), a += StrLen(x2) - StrLen(x)
        if (x = "")
            return
        dob := s = "*" ? "(?<!\*)\*(?:\*\*)?(?!\*)" : ""     ; ** no cuenta como *
        if (StrLen(x) > 2 * n && SubStr(x, 1, n) == s && SubStr(x, -n) == s && (s != "*" || SubStr(x, 2, 1) != "*" || SubStr(x, 1, 3) = "***"))
            return App.Cambia(t, a, b, SubStr(x, n + 1, StrLen(x) - 2 * n))
        f := t.Rango(Max(0, a - 3), a), e := t.Rango(b, b + 3)
        if (a >= n && SubStr(f, -n) == s && SubStr(e, 1, n) == s && (s != "*" || SubStr(f, -2) != "**" || f = "***"))
            return App.Cambia(t, a - n, b + n, x)
        r := ""
        for l in StrSplit(x, "`r")                          ; cada línea lleva su propio par
            r .= (A_Index = 1 ? "" : "`r") (RegExMatch(l, "^(\s*(?:(?:[-*+]|\d+[.)])\s+(?:\[[ xX]\]\s)?|>\s?|#{1,6}\s+)?)(.*?)(\s*)$", &g) && g.Len[2] ? g[1] s g[2] s g[3] : l)
        App.Cambia(t, a, b, r, InStr(r, "`r") ? "" : a + n, InStr(r, "`r") ? "" : a + StrLen(r) - n)
    }
    static PorLinea(fn) {
        t := App.Doc, q := t.Sel, r := App.Lineas(t), s := t.Rango(r[1], r[2]), n := "", k := 0, ls := StrSplit(s, "`r")
        if !ls.Length
            ls.Push("")
        for l in ls
            k += (l != "" || ls.Length = 1), n .= (A_Index = 1 ? "" : "`r") (l = "" && ls.Length > 1 ? "" : fn(l, k))
        if !(n == s)
            App.Cambia(t, r[1], r[2], n, ls.Length > 1 ? "" : r[1] + StrLen(n), ls.Length > 1 ? "" : r[1] + StrLen(n))
    }
    static Titulo(n) => this.PorLinea((l, k) => (n ? StrReplace(Format("{:" n "}", ""), " ", "#") " " : "") RegExReplace(l, "^\s*#{1,6}[ \t]+"))
    static pLis := "^(\s*)(?:[-*+]|\d{1,9}[.)])[ \t]+(?:\[[ xX]\][ \t])?"
    static Lista(tipo) {
        t := App.Doc, r := App.Lineas(t), es := tipo = "num" ? "^\s*\d+[.)]\s" : tipo = "tarea" ? "^\s*[-*+]\s+\[[ xX]\]\s" : "^\s*[-*+]\s+(?!\[[ xX]\]\s)", ya := true
        for l in StrSplit(t.Rango(r[1], r[2]), "`r")
            ya := ya && (l = "" || RegExMatch(l, es))
        ya := ya && r[2] > r[1]
        this.PorLinea((l, k) => (RegExMatch(l, "^\s*", &g), x := RegExReplace(l, this.pLis, "$1"), g[0] (ya ? "" : tipo = "num" ? k ". " : tipo = "tarea" ? "- [ ] " : "- ") LTrim(x)))
    }
    static Cita() => this.PorLinea((l, k) => RegExMatch(l, "^\s*>\s?") ? RegExReplace(l, "^\s*>\s?") : "> " l)
    static Tilda() {                                        ; marca o desmarca la tarea de la línea
        t := App.Doc, q := t.Sel, i := t.Inicio(q[2]), l := t.Rango(i, t.Fin(q[2]))
        if RegExMatch(l, "^\s*(?:[-*+]|\d+[.)])\s+\[([ xX])\]", &g)
            App.Cambia(t, i + g.Pos[1] - 1, i + g.Pos[1], g[1] = " " ? "x" : " ", q[1], q[2])
        else
            this.Lista("tarea")
    }
    static Linea() {
        t := App.Doc, f := t.Fin(t.Sel[2]), v := t.Inicio(f) = f
        App.Cambia(t, f, f, (v ? "" : "`r") "`r---`r`r", f + (v ? 6 : 7), f + (v ? 6 : 7))
    }
    static Codigo() {
        t := App.Doc, q := t.Sel
        if !InStr(t.Rango(q[1], q[2]), "`r")
            return this.Envuelve("``")
        r := App.Lineas(t), App.Cambia(t, r[1], r[2], "``````" "`r" t.Rango(r[1], r[2]) "`r" "``````")
    }
    static Limpia() {                                       ; saca los símbolos de formato y deja el texto
        t := App.Doc, q := t.Sel, r := App.Lineas(t), n := ""
        for l in StrSplit(t.Rango(r[1], r[2]), "`r")
            n .= (A_Index = 1 ? "" : "`r") this.Pelado(l)
        App.Cambia(t, r[1], r[2], n)
    }
    static Pelado(l) {
        l := RegExReplace(l, "^\s*#{1,6}[ \t]+"), l := RegExReplace(l, "^\s*(?:>\s?)+"), l := RegExReplace(l, this.pLis, "$1")
        l := RegExReplace(l, "!?\[([^\[\]]*)\]\([^()]*\)", "$1"), l := RegExReplace(l, "(\*\*|__)(?=\S)(.+?)(?<=\S)\1", "$2"), l := RegExReplace(l, "~~(?=\S)(.+?)(?<=\S)~~", "$1")
        return RegExReplace(RegExReplace(l, "\*(?![\s*])([^*]+?)(?<!\s)\*", "$1"), "``([^``]+)``", "$1")
    }
    static Enlace() {
        t := App.Doc, q := t.Sel, x := t.Rango(q[1], q[2])
        if InStr(x, "`r")
            return App.Aviso("Seleccioná texto de una sola línea")
        App.eds["url"] := Ed(RegExMatch(x, "^https?://\S+$") ? x : RegExMatch(p := Trim(SubStr(A_Clipboard, 1, 2000), " `t`r`n"), "^https?://\S+$") ? p : "https://"), e := App.eds["url"], e.a := 0
        pone() {
            u := StrReplace(Trim(App.eds["url"].t), " ", "%20")
            if (u = "" || u = "https://")
                return
            if (x = "" || x = u)
                App.Cambia(t, q[1], q[2], "[texto](" u ")", q[1] + 1, q[1] + 6)
            else
                App.Cambia(t, q[1], q[2], "[" x "](" u ")", q[1] + StrLen(x u) + 4, q[1] + StrLen(x u) + 4)
        }
        App.Pregunta("Insertar un enlace", x = "" ? "Pegá la dirección:" : "Dirección para «" (StrLen(x) > 40 ? SubStr(x, 1, 40) "…" : x) "»:", [["Insertar", pone], ["Cancelar", 0]], "url")
    }
    static AbreEnlace(t, cp) {                              ; Ctrl + clic
        i := t.Inicio(cp), l := t.Rango(i, t.Fin(cp)), p := cp - i, u := ""
        this.Cada(l, "\[[^\[\]]*\]\(([^()\s]+)[^()]*\)|(https?://[^\s<>()]+)", (k, g) => p >= k && p <= k + g.Len ? u := g[1] g[2] : 0)
        if !RegExMatch(u, "i)^(https?://|mailto:)[^\s`"]+$")
            return false
        try Run(u)
        return true
    }
    ; ── Tablas ──
    static Tabla(f, c) {
        t := App.Doc, q := t.Sel, i := t.Inicio(q[1]), v := t.Rango(i, t.Fin(q[1])) = "", r := []
        loop f {
            y := A_Index, x := []
            loop c
                x.Push("")
            r.Push(x)
        }
        al := []
        loop c
            al.Push("")
        p := v ? i : t.Fin(q[1]), pre := v ? "" : "`r`r"
        App.Cambia(t, p, p, pre this.Arma(r, al) "`r", p + StrLen(pre) + 2, p + StrLen(pre) + 2)
    }
    static Celdas(l) {
        r := []
        for x in StrSplit(RegExReplace(StrReplace(Trim(l), "\|", Chr(1)), "^\||\|$"), "|")
            r.Push(StrReplace(Trim(x), Chr(1), "\|"))
        return r
    }
    static Arma(r, al) {                                    ; alinea las columnas para que se lea como tabla
        an := [], s := ""
        for i in al {
            k := A_Index, m := 3
            for f in r
                m := Max(m, f.Length >= k ? StrLen(f[k]) : 0)
            an.Push(m)
        }
        for f in r {
            s .= (A_Index = 1 ? "" : "`r") "|"
            for m in an
                x := f.Length >= A_Index ? f[A_Index] : "", s .= " " x Format("{:" (m - StrLen(x)) "}", "") " |"
            if (A_Index = 1) {
                s .= "`r|"
                for m in an
                    s .= " " (InStr(al[A_Index], "i") ? ":" : "-") StrReplace(Format("{:" m - 2 "}", ""), " ", "-") (InStr(al[A_Index], "d") ? ":" : "-") " |"
            }
        }
        return s
    }
    static LeeTabla(t) {                                    ; la tabla donde está el cursor
        c := t.Sel[2], es := (l) => RegExMatch(l, "^\s*\|.*\|\s*$"), a := t.Inicio(c), b := t.Fin(c)
        if !es(t.Rango(a, b))
            return 0
        while (a > 0 && es(t.Rango(p := t.Inicio(a - 1), a - 1)))
            a := p
        n := t.Largo()
        while (b < n && es(t.Rango(b + 1, p := t.Fin(b + 1))))
            b := p
        ls := StrSplit(t.Rango(a, b), "`r"), r := [], al := [], fila := t.Saltos(c) - t.Saltos(a) + 1
        i := t.Inicio(c), StrReplace(StrReplace(t.Rango(i, c), "\|", "  "), "|", "", , &col)
        if (ls.Length < 2 || !RegExMatch(ls[2], "^[\s|:\-]+$"))
            return 0
        for x in this.Celdas(ls[2])
            al.Push((SubStr(x, 1, 1) = ":" ? "i" : "") (SubStr(x, -1) = ":" ? "d" : ""))
        for l in ls
            if (A_Index != 2)
                r.Push(this.Celdas(l))
        return {a: a, b: b, r: r, al: al, f: fila = 1 ? 1 : Max(1, fila - 1), c: Max(1, Min(al.Length, col))}
    }
    static Modifica(op) {
        t := App.Doc
        if !(q := this.LeeTabla(t))
            return App.Aviso("Poné el cursor adentro de una tabla")
        switch op {
            case "fila":
                x := []
                loop q.al.Length
                    x.Push("")
                q.r.InsertAt(q.f + 1, x), q.f++
            case "col":
                for f in q.r {
                    while (f.Length < q.al.Length)
                        f.Push("")
                    f.InsertAt(q.c + 1, "")
                }
                q.al.InsertAt(q.c + 1, ""), q.c++
            case "-fila":
                if (q.f = 1)
                    return App.Aviso("La primera fila es el encabezado: no se puede quitar")
                q.r.RemoveAt(q.f), q.f := Min(q.f, q.r.Length)
            case "-col":
                if (q.al.Length = 1)
                    return App.Cambia(t, q.a, q.b, "", q.a, q.a)
                for f in q.r
                    (f.Length >= q.c) ? f.RemoveAt(q.c) : 0
                q.al.RemoveAt(q.c), q.c := Min(q.c, q.al.Length)
            case "i", "id", "d": q.al[q.c] := op
        }
        s := this.Arma(q.r, q.al), p := q.f = 1 ? 0 : InStr(s, "`r", , 1, q.f)
        App.Cambia(t, q.a, q.b, s, q.a, q.a), x := InStr(s, "|", , p + 1, q.c)
        t.PonSel(q.a + x + 1)
    }
    ; ── Enter dentro de una lista ──
    static Enter(t) {
        q := t.Sel, i := t.Inicio(q[1]), l := t.Rango(i, q[1])
        if !RegExMatch(l, "^(\s*)(?:([-*+])|(\d{1,9})([.)]))([ \t]+)(\[[ xX]\][ \t])?|^(\s*(?:>\s?)+)", &g)
            return false
        if (StrLen(l) = g.Len && t.Fin(q[2]) = q[2]) {      ; renglón vacío: termina la lista
            App.Cambia(t, i, q[2], "", i, i)
            return true
        }
        t.Mete("`r" (g[7] != "" ? g[7] : g[1] (g[2] != "" ? g[2] : g[3] + 1 g[4]) g[5] (g[6] != "" ? "[ ] " : ""))), t.S(0xB7)
        return true
    }
    ; ── Exportar a HTML ──
    static Esc(s) => StrReplace(StrReplace(StrReplace(StrReplace(s, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"), '"', "&quot;")
    static EnLinea(s) {
        g := [], sal := ""
        Guarda(h) => (g.Push(h), Chr(1) g.Length Chr(2))
        p := 1
        while (i := RegExMatch(s, "(``+)([^``](?:.*?[^``])?)\1(?!``)|(!?)\[([^\[\]]*)\]\(([^()\s]*(?:\([^()]*\))?)[^()]*\)|https?://[^\s<>()]+", &m, p)) {
            sal .= SubStr(s, p, i - p), u := m[5] != "" ? m[5] : m[0]
            if (m[1] != "")
                sal .= Guarda("<code>" this.Esc(m[2]) "</code>")
            else if (RegExMatch(u, "i)^\s*(javascript|data|vbscript):"))
                sal .= this.Esc(m[4])
            else if (m[3] = "!")
                sal .= Guarda('<img src="' this.Esc(u) '" alt="' this.Esc(m[4]) '">')
            else if InStr(m[0], "[") = 1
                sal .= Guarda('<a href="' this.Esc(u) '">') this.Esc(m[4]) Guarda("</a>")
            else
                sal .= Guarda('<a href="' this.Esc(u) '">' this.Esc(u) "</a>")
            p := i + m.Len
        }
        s := this.Esc2(sal SubStr(s, p))
        s := RegExReplace(s, "(\*\*|__)(?=\S)(.+?)(?<=\S)\1(?!\*)", "<strong>$2</strong>"), s := RegExReplace(s, "~~(?=\S)(.+?)(?<=\S)~~", "<del>$1</del>")
        s := RegExReplace(s, "\*(?![\s*])([^*]+?)(?<!\s)\*", "<em>$1</em>"), s := RegExReplace(s, "(?<!\w)_(?![\s_])([^_]+?)(?<!\s)_(?!\w)", "<em>$1</em>")
        for h in g
            s := StrReplace(s, Chr(1) A_Index Chr(2), h)
        return s
    }
    static Esc2(s) => RegExReplace(this.Esc(s), "&amp;(lt|gt|quot|amp);", "&$1;")
    static Html(tx, tit) {
        h := "", ls := StrSplit(tx, "`r"), i := 1, n := ls.Length, E := ObjBindMethod(this, "EnLinea")
        while i <= n {
            l := ls[i]
            if (Trim(l) = "")
                i++
            else if RegExMatch(l, "^\s*(``````|~~~)", &m) {
                h .= "<pre><code>", i++
                while (i <= n && !(InStr(LTrim(ls[i]), m[1]) = 1))
                    h .= this.Esc(ls[i++]) "`n"
                h .= "</code></pre>`n", i++
            } else if RegExMatch(l, "^(#{1,6})[ \t]+(.*?)\s*#*$", &m)
                h .= "<h" m.Len[1] ">" E(m[2]) "</h" m.Len[1] ">`n", i++
            else if RegExMatch(l, "^\s*(?:(?:-\s*){3,}|(?:\*\s*){3,}|(?:_\s*){3,})$")
                h .= "<hr>`n", i++
            else if (RegExMatch(l, "^\s*\|.*\|\s*$") && i < n && RegExMatch(ls[i + 1], "^\s*\|[\s|:\-]+\|\s*$")) {
                al := [], cab := true
                for x in this.Celdas(ls[i + 1])
                    al.Push(RegExMatch(x, "^:.*:$") ? ' style="text-align:center"' : SubStr(x, -1) = ":" ? ' style="text-align:right"' : "")
                h .= "<table>`n"
                while (i <= n && RegExMatch(ls[i], "^\s*\|.*\|\s*$")) {
                    h .= "<tr>"
                    for x in this.Celdas(ls[i])
                        h .= "<" (cab ? "th" : "td") (A_Index <= al.Length ? al[A_Index] : "") ">" E(StrReplace(x, "\|", "|")) "</" (cab ? "th" : "td") ">"
                    h .= "</tr>`n", i += cab ? 2 : 1, cab := false
                }
                h .= "</table>`n"
            } else if RegExMatch(l, "^\s*>") {
                x := ""
                while (i <= n && RegExMatch(ls[i], "^\s*>\s?(.*)$", &m))
                    x .= (x = "" ? "" : "<br>") E(m[1]), i++
                h .= "<blockquote>" x "</blockquote>`n"
            } else if RegExMatch(l, this.pLis) {
                pila := []
                while (i <= n && RegExMatch(ls[i], "^(\s*)([-*+]|\d{1,9}[.)])[ \t]+(\[([ xX])\][ \t])?(.*)$", &m)) {
                    k := StrLen(StrReplace(m[1], "`t", "    ")), tp := RegExMatch(m[2], "\d") ? "ol" : "ul"
                    while (pila.Length && (pila[-1][1] > k || pila[-1][1] = k && pila[-1][2] != tp))
                        h .= "</li></" pila.Pop()[2] ">"
                    if (pila.Length && pila[-1][1] = k)
                        h .= "</li>"
                    else
                        pila.Push([k, tp]), h .= "<" tp ">`n"
                    h .= "<li>" (m[3] = "" ? "" : '<input type="checkbox" disabled' (m[4] = " " ? "" : " checked") "> ") E(m[5]), i++
                }
                while pila.Length
                    h .= "</li></" pila.Pop()[2] ">"
                h .= "`n"
            } else {
                x := ""
                while (i <= n && Trim(ls[i]) != "" && !RegExMatch(ls[i], "^\s*(#{1,6}\s|>|``````|~~~|\|.*\|\s*$)") && !(RegExMatch(ls[i], this.pLis)))
                    x .= (x = "" ? "" : "<br>`n") E(ls[i++])
                if (x = "")
                    x := E(ls[i++])
                h .= "<p>" x "</p>`n"
            }
        }
        return '<!DOCTYPE html>`n<html lang="es">`n<head>`n<meta charset="utf-8">`n<meta name="viewport" content="width=device-width, initial-scale=1">`n<title>' this.Esc(tit) "</title>`n<style>`n"
            . "body{font:17px/1.6 'Segoe UI',system-ui,sans-serif;max-width:760px;margin:40px auto;padding:0 20px;color:#1b1b1b;background:#fff}`n"
            . "code{font-family:Consolas,monospace;background:#eef0f3;padding:1px 5px;border-radius:4px}pre{background:#eef0f3;padding:14px;border-radius:8px;overflow:auto}pre code{padding:0}`n"
            . "table{border-collapse:collapse}th,td{border:1px solid #c9ced6;padding:6px 12px;text-align:left}blockquote{margin:0;padding-left:16px;border-left:4px solid #60a5d8;color:#555}a{color:#005fb8}img{max-width:100%}`n"
            . "@media(prefers-color-scheme:dark){body{color:#ededed;background:#1a1c1f}code,pre{background:#2a2d32}th,td{border-color:#454a52}blockquote{color:#b4b4b4}a{color:#60cdff}}`n</style>`n</head>`n<body>`n" h "</body>`n</html>`n"
    }
}

; ══════════════════════════ ORTOGRAFÍA ════════════════════════════════
; Usa el corrector que ya trae Windows (el mismo diccionario que otros programas)
class Orto {
    static fab := 0, ch := 0, idioma := "", mal := [], sub := 0, estado := 0, nombres := []
    static Init() {
        this.ch := 0, this.estado := -1
        try {
            if !this.fab
                this.fab := ComObject("{7AB36653-1796-484B-BDFA-E74F1DB7C1DC}", "{8E018A9D-2415-4677-BF08-794EA61F94BB}")
            L := this.Idiomas(), b := Buffer(170, 0), DllCall("GetUserDefaultLocaleName", "ptr", b, "int", 85), u := StrGet(b), k := ""
            for q in [App.idiomaO, u, SubStr(u, 1, 2) "-ES", SubStr(u, 1, 2) "-MX", SubStr(u, 1, 2)]
                for x in L
                    if (k = "" && q != "" && (x = q || StrLen(q) = 2 && SubStr(x, 1, 2) = q))
                        k := x
            if (k = "")
                return false
            ComCall(5, this.fab, "wstr", k, "ptr*", &p := 0), this.ch := ComValue(13, p), this.idioma := k, this.estado := 1
        }
        return this.estado = 1
    }
    static Idiomas() {
        if (this.nombres.Length || !this.fab)
            return this.nombres
        try ComCall(3, this.fab, "ptr*", &e := 0), this.nombres := this.Lee(e)
        return this.nombres
    }
    static Lee(e) {                                         ; lista de textos de Windows (IEnumString)
        r := []
        while (r.Length < 200 && !ComCall(3, e, "uint", 1, "ptr*", &s := 0, "uint*", &n := 0, "int") && s)
            r.Push(StrGet(s, "UTF-16")), DllCall("ole32\CoTaskMemFree", "ptr", s)
        ObjRelease(e)
        return r
    }
    static Activa => App.orto && (this.estado || this.Init()) && this.estado = 1
    ; devuelve [{a, n, acc, por}]. acc 2: Windows está seguro de la corrección «por»
    static Revisa(tx) {
        r := []
        if (tx = "" || ComCall(4, this.ch, "wstr", tx, "ptr*", &en := 0, "int") < 0 || !en)
            return r
        while (r.Length < 500 && !ComCall(3, en, "ptr*", &er := 0, "int") && er) {
            ComCall(3, er, "uint*", &a := 0), ComCall(4, er, "uint*", &n := 0), ComCall(5, er, "int*", &acc := 0), por := ""
            if (acc = 2 && !ComCall(6, er, "ptr*", &s := 0, "int") && s)
                por := StrGet(s, "UTF-16"), DllCall("ole32\CoTaskMemFree", "ptr", s)
            r.Push({a: a, n: n, acc: acc, por: por}), ObjRelease(er)
        }
        ObjRelease(en)
        return r
    }
    static Sugiere(p) {
        r := []
        try ComCall(5, this.ch, "wstr", p, "ptr*", &e := 0), r := this.Lee(e)
        return r
    }
    static Agrega(p) {
        try ComCall(6, this.ch, "wstr", p)
        this.Mira(true)
    }
    static Omite(p) {
        try ComCall(7, this.ch, "wstr", p)
        this.Mira(true)
    }
    static Sirve(t) => t.md || t.ruta = "" || RegExMatch(t.ruta, "i)\.(txt|md|markdown)$")   ; en código marcaría todo
    ; revisa solo lo que se está viendo
    static Mira(ya := false) {
        t := App.Doc, ant := this.mal.Length, this.mal := []
        if (!t || !App.H.h || !this.Activa || !this.Sirve(t)) {
            if (ant && t)
                DllCall("InvalidateRect", "ptr", t.h, "ptr", 0, "int", 1)
            return
        }
        this.Cuelga(t), f := t.S(0xCE), n := t.S(0xBA), vis := Ceil(App.zh * Gfx.esc / Max(1, App.AltoMin())) + 1
        a := t.Inicio(Max(0, t.S(0xBB, f))), u := f + vis >= n ? t.Largo() : t.S(0xBB, f + vis), u := t.Fin(Min(u, a + 20000)), c := t.Sel[2], tx := t.Rango(a, u)
        ; no se revisa el código, los enlaces ni los nombres con símbolos: se tapan con espacios
        for p in [Rico.A "[^\r" Rico.Z "]*" Rico.Z, "``[^``\r]+``", "\]\([^)\r]*\)", "(?:https?://|www\.)\S+", "\S*[@\\/_\d]\S*"]
            i := 1, tx := this.Blanco(tx, p)
        for e in this.Revisa(tx)
            if (ya || !(c >= a + e.a && c <= a + e.a + e.n))    ; la palabra que se está escribiendo todavía no
                this.mal.Push({a: a + e.a, n: e.n})
        if (this.mal.Length || ant)
            DllCall("InvalidateRect", "ptr", t.h, "ptr", 0, "int", 1)
    }
    static Blanco(s, p) {
        i := 1
        while (i := RegExMatch(s, p, &g, i))
            s := SubStr(s, 1, i - 1) Format("{:" g.Len "}", "") SubStr(s, i + g.Len), i += g.Len
        return s
    }
    static Corre(t, d) {                                    ; mientras se escribe, las marcas acompañan al texto
        c := t.Sel[2], r := []
        for e in this.mal
            if (e.a >= c - Max(0, d))
                r.Push({a: e.a + d, n: e.n})
            else if (e.a + e.n < c - Max(0, d))
                r.Push(e)
        this.mal := r
    }
    static En(cp) {
        for e in this.mal
            if (cp >= e.a && cp <= e.a + e.n)
                return e
        return 0
    }
    static Cuelga(t) {
        if t.HasOwnProp("colg")
            return
        if !this.sub
            this.sub := CallbackCreate(ObjBindMethod(this, "Proc"), "F", 6)
        t.colg := DllCall("comctl32\SetWindowSubclass", "ptr", t.h, "ptr", this.sub, "uptr", 1, "uptr", 0)
    }
    static Proc(h, m, w, l, id, ref) {
        r := DllCall("comctl32\DefSubclassProc", "ptr", h, "uint", m, "ptr", w, "ptr", l, "ptr")
        if (m = 0x0F && (t := App.Doc) && t.h = h) {
            if t.cua.Length
                Rico.Dibuja(t)
            if this.mal.Length
                this.Dibuja(t)
        }
        return r
    }
    static Dibuja(t) {                                      ; ondita roja debajo de cada palabra
        static lap := DllCall("CreatePen", "int", 0, "int", 1, "uint", 0x5050F0, "ptr")
        dc := DllCall("GetDC", "ptr", t.h, "ptr"), v := DllCall("SelectObject", "ptr", dc, "ptr", lap, "ptr"), n := t.S(0xBA), k := Max(1, Round(Gfx.esc)), b := Buffer(8), alM := App.AltoMin(), lar := t.Largo()
        for e in this.mal {
            if (e.a + e.n > lar)
                continue
            t.S(0xD6, b.Ptr, e.a), x := NumGet(b, 0, "int"), y := NumGet(b, 4, "int"), t.S(0xD6, b.Ptr, e.a + e.n), x2 := NumGet(b, 0, "int"), y2 := NumGet(b, 4, "int")
            if (y2 != y || x2 <= x || y < -200 || y > App.zh * Gfx.esc)
                continue
            li := t.S(0x436, 0, e.a), pie := li + 1 < n ? t.Y(t.S(0xBB, li + 1)) : y + alM, pie := pie > y ? pie - 1 : y + alM
            c := Min(200, (x2 - x) // (2 * k) + 1), p := Buffer(c * 8)
            loop c
                NumPut("int", x + (A_Index - 1) * 2 * k, "int", pie - (A_Index & 1 ? 0 : 2 * k), p, (A_Index - 1) * 8)
            DllCall("Polyline", "ptr", dc, "ptr", p, "int", c)
        }
        DllCall("SelectObject", "ptr", dc, "ptr", v), DllCall("ReleaseDC", "ptr", t.h, "ptr", dc)
    }
    ; al terminar una palabra, corrige solo si Windows no tiene dudas
    static Auto(t) {
        if (!App.autoC || !this.Activa || !this.Sirve(t))
            return
        q := t.Sel
        if (q[1] != q[2])
            return
        i := t.Inicio(q[1]), s := Sano(t.Rango(Max(i, q[1] - 60), q[1]))
        if !RegExMatch(s, "(?:^|[\s(¿¡«`"])([\p{L}]{2,40})$", &g)
            return
        for e in this.Revisa(g[1])
            if (e.acc = 2 && e.por != "" && e.a = 0 && e.n = g.Len[1])
                App.Cambia(t, q[1] - g.Len[1], q[1], e.por, q[1] - g.Len[1] + StrLen(e.por), q[1] - g.Len[1] + StrLen(e.por))
    }
}

; ══════════════════════════ VISTA CON FORMATO ═════════════════════════
; Acá no hay símbolos: la negrita es negrita. Se convierte desde Markdown al abrir y a Markdown al guardar.
; Atributos de un tramo: 1 negrita · 2 cursiva · 4 tachado · 8 código · 16 enlace · 32 oculto (la dirección del enlace)
class Rico {
    static A := Chr(0xE001), Z := Chr(0xE002), hr := "──────────────────────────────"
    static reTab := "^\s*\|.*\|\s*$", reCer := "^\s*(``````|~~~)", rePre := "^(\s*)((?:▌ ?)*)(\s*)(?:(•|☐|☑)[ \t]|(\d{1,9}[.)])[ \t](?:(☐|☑)[ \t])?)?"
    ; ── De Markdown a tramos ──
    static Analiza(l, st) {
        if RegExMatch(l, this.reCer)
            return (st.cerca := !st.cerca, {r: [[l, 0]], h: 0, raw: 2})
        if (st.cerca || RegExMatch(l, this.reTab))
            return {r: l = "" ? [] : [[l, 0]], h: 0, raw: st.cerca ? 2 : 1}
        if !RegExMatch(l, "[\\``*_~\[]|^\s*[-+>#\d]|https?://")
            return {r: l = "" ? [] : [[l, 0]], h: 0, raw: 0}
        if RegExMatch(l, "^\s*(?:(?:-\s*){3,}|(?:\*\s*){3,}|(?:_\s*){3,})$")
            return {r: [[this.hr, 0]], h: 0, raw: 0}
        h := 0, pre := ""
        if RegExMatch(l, "^(#{1,6})[ \t]+(?=\S)", &m)
            h := m.Len[1], l := SubStr(l, m.Len + 1)
        else {
            if RegExMatch(l, "^\s*(?:>[ \t]?)+", &m)
                StrReplace(m[0], ">", "", , &k), pre := StrReplace(Format("{:" k "}", ""), " ", "▌ "), l := SubStr(l, m.Len + 1)
            if RegExMatch(l, "^(\s*)([-*+]|\d{1,9}[.)])[ \t]+(?:\[([ xX])\][ \t]+)?", &m)
                num := RegExMatch(m[2], "\d"), pre .= m[1] (num ? m[2] " " : m[3] = "" ? "• " : "") (m[3] = "" ? "" : m[3] = " " ? "☐ " : "☑ "), l := SubStr(l, m.Len + 1)
        }
        r := []
        if (pre != "")
            r.Push([pre, 0])
        this.Inline(l, 0, r)
        return {r: this.Une(r), h: h, raw: 0}
    }
    static Inline(s, at, r) {
        i := 1, n := StrLen(s)
        while (i <= n) {
            p := RegExMatch(s, "[\\``*_~\[!]|https?://", , i)
            if !p
                return r.Push([SubStr(s, i), at])
            if (p > i)
                r.Push([SubStr(s, i, p - i), at])
            i := p, c := SubStr(s, i, 1), g := 0
            switch c {
                case "\":
                    if RegExMatch(s, "A)\\([\\``*_~\[\](){}#+\-.!>|])", &g, i)
                        r.Push([g[1], at])
                case "``":
                    if RegExMatch(s, "A)(``+)([^``](?:.*?[^``])?)\1(?!``)", &g, i)
                        r.Push([g[2], at & 16 | 8])
                case "!":
                    if RegExMatch(s, "A)!\[[^\[\]]*\]\([^()]*\)", &g, i)
                        r.Push([g[0], at])
                case "h":
                    if RegExMatch(s, "A)https?://[^\s<>*]+", &g, i)
                        r.Push([g[0], at])
                case "[":
                    if (!(at & 16) && RegExMatch(s, "A)\[([^\[\]]+)\]\(([^()]+(?:\([^()]*\)[^()]*)*)\)", &g, i))
                        this.Inline(g[1], at | 16, r), r.Push([this.A g[2] this.Z, 32])
                default:
                    pats := c = "*" ? [["A)\*\*\*(?=[^\s*])(.+?)(?<=[^\s*])\*\*\*(?!\*)", 3], ["A)\*\*(?=\S)(.+?)(?<=\S)\*\*(?!\*)", 1], ["A)\*(?![\s*])((?:[^*]|\*\*[^*]+\*\*)+?)(?<![\s*])\*(?!\*)", 2]]
                        : c = "~" ? [["A)~~(?=\S)(.+?)(?<=\S)~~", 4]] : [["A)__(?=\S)(.+?)(?<=\S)__(?![\w_])", 1], ["A)_(?![\s_])((?:[^_]|(?<=\w)_(?=\w))+?)(?<![\s_])_(?![\w_])", 2]]
                    if !(c = "_" && i > 1 && RegExMatch(Sano(SubStr(s, i - 1, 1)), "\w"))
                        for q in pats
                            if RegExMatch(s, q[1], &g, i) {
                                this.Inline(g[1], at | q[2], r)
                                break
                            }
                    if !g
                        RegExMatch(s, "A)\Q" c "\E+", &g, i), r.Push([g[0], at])
            }
            if !g
                r.Push([c, at]), i++
            else
                i += g.Len
        }
    }
    static Une(r) {
        o := []
        for q in r
            if (q[1] != "")
                (o.Length && o[-1][2] = q[2] && !(q[2] & 32)) ? o[-1][1] .= q[1] : o.Push([q[1], q[2]])
        return o
    }
    ; ── De tramos a Markdown ──
    ; deja los tramos como los puede expresar Markdown: sin espacios en las puntas y cada enlace con su dirección
    static Norma(r) {
        o := [], ini := 1
        for q in r {
            if (q[2] & 32) {
                if (RegExMatch(q[1], "^" this.A "([^" this.A this.Z "]+)" this.Z "$", &g)) {
                    k := o.Length
                    while (k > 0 && o[k][2] & 16 && o[k][3] = "")
                        o[k][3] := g[1] Chr(1) o.Length, k--
                }
                continue
            }
            if (q[2] & 8 || !(q[2] & 7))
                o.Push([q[1], q[2], ""])
            else {
                x := LTrim(q[1]), y := RTrim(x)
                for p in [SubStr(q[1], 1, StrLen(q[1]) - StrLen(x)), y, SubStr(x, StrLen(y) + 1)]
                    if (p != "")
                        o.Push([p, q[2], ""])
            }
        }
        for q in o
            if (q[2] & 16 && q[3] = "")
                q[2] &= ~16
        for q in o {
            if (!(q[2] & 7) || q[2] & 8 || Trim(q[1]) != "")
                continue
            i := A_Index, iz := 0, de := 0, k := i - 1
            while (k > 0 && Trim(o[k][1]) = "" && !(o[k][2] & 8))
                k--
            iz := k > 0 ? o[k][2] : 0, k := i + 1
            while (k <= o.Length && Trim(o[k][1]) = "" && !(o[k][2] & 8))
                k++
            de := k <= o.Length ? o[k][2] : 0, q[2] := q[2] & 24 | q[2] & iz & de & 7
        }
        f := []
        for q in o
            (f.Length && f[-1][2] = q[2] && f[-1][3] == q[3]) ? f[-1][1] .= q[1] : f.Push(q)
        return f
    }
    static Firma(o) {
        s := o.h Chr(2)
        for q in this.Norma(o.r)
            s .= q[1] Chr(3) q[2] Chr(4) RegExReplace(q[3], Chr(1) "\d+$") Chr(2)
        return s
    }
    static memo := Map()
    static Escribe(o) {
        if (o.raw || o.r.Length < 2 && !o.h)
            return this.Escribe1(o)
        k := o.h
        for q in o.r
            k .= Chr(2) q[2] Chr(3) q[1]
        if !this.memo.Has(k) {
            if (this.memo.Count > 4000)
                this.memo.Clear()
            this.memo[k] := this.Escribe1(o)
        }
        return this.memo[k]
    }
    static Escribe1(o) {
        if o.raw {
            s := ""
            for q in o.r
                s .= q[2] & 32 ? "" : q[1]
            return s
        }
        if !o.r.Length
            return ""
        if (o.r.Length = 1 && !o.r[1][2] && !o.h && !RegExMatch(o.r[1][1], "[\\``*_~\[]|^\s*[-+>#•☐☑▌─\d]"))
            return o.r[1][1]
        if (o.r[1][1] ~= "^─{10,}$")
            return "---"
        r := this.Norma(o.r), pre := ""
        if o.h
            pre := StrReplace(Format("{:" o.h "}", ""), " ", "#") " "
        else if (r.Length && RegExMatch(r[1][1], this.rePre, &g) && g.Len) {
            StrReplace(g[2], "▌", "", , &k), pre := (k ? StrReplace(Format("{:" k "}", ""), " ", "> ") : g[1]) g[3]
            pre .= g[4] = "•" ? "- " : g[4] = "☐" ? "- [ ] " : g[4] = "☑" ? "- [x] " : g[5] != "" ? g[5] " " (g[6] = "" ? "" : g[6] = "☐" ? "[ ] " : "[x] ") : ""
            r[1] := [SubStr(r[1][1], g.Len + 1), r[1][2], r[1][3]]
        }
        if (!o.h && r.Length && pre = "" && !(r[1][2]) && r[1][1] ~= "^\s*([-+*>]|#{1,6})\s")
            r[1] := [RegExReplace(r[1][1], "^\s*\K(?=\S)", Chr(5)), 0, ""]      ; escrito a mano, no es una lista ni un título
        f := this.Firma(o), prim := ""
        for v in [["*", false], ["_", false], ["*", true], ["_", true]] {
            s := pre StrReplace(this.Marca(r, v[1], v[2]), Chr(5), "\")
            if (A_Index = 1)
                prim := s
            if (this.Firma(this.Analiza(s, {cerca: false})) == f)
                return s
        }
        return prim
    }
    static Marca(r, cur, esc) {
        s := "", pila := [], n := r.Length
        for q in r {
            i := A_Index, quiere := []
            for b in [16, 1, 4, 2]
                if (q[2] & b) {
                    k := i, id := b = 16 ? "L" q[3] : b
                    while (k < n && r[k + 1][2] & b && (b != 16 || r[k + 1][3] == q[3]))
                        k++
                    quiere.Push([id, k])
                }
            ok := pila.Length                               ; cierra lo que ya no va
            loop pila.Length {
                j := A_Index, esta := false
                for w in quiere
                    esta := esta || w[1] == pila[j][1]
                if !esta {
                    ok := j - 1
                    break
                }
            }
            while (pila.Length > ok)
                s .= this.Cierre(pila.Pop()[1], cur)
            nue := []
            for w in quiere {
                esta := false
                for x in pila
                    esta := esta || x[1] == w[1]
                if esta
                    continue
                k := 1                                      ; primero abre lo que termina más lejos
                while (k <= nue.Length && nue[k][2] >= w[2])
                    k++
                nue.InsertAt(k, w)
            }
            for w in nue
                pila.Push(w), s .= SubStr(w[1], 1, 1) = "L" ? "[" : this.Cierre(w[1], cur)
            if (q[2] & 8) {
                k := 1
                while InStr(q[1], x := StrReplace(Format("{:" k "}", ""), " ", "``"))
                    k++
                s .= x q[1] x
            } else
                s .= esc ? RegExReplace(q[1], "([\\``*_~\[\]])", "\$1") : q[1]
        }
        while pila.Length
            s .= this.Cierre(pila.Pop()[1], cur)
        return s
    }
    static Cierre(id, cur) => id = 1 ? "**" : id = 2 ? cur : id = 4 ? "~~" : "](" RegExReplace(SubStr(id, 2), Chr(1) "\d+$") ")"
    ; ── Aspecto (RTF) ──
    static Aspecto(papel := false) {
        dc := DllCall("GetDC", "ptr", 0, "ptr"), sis := DllCall("GetDeviceCaps", "ptr", dc, "int", 90), DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        e := {fs: papel ? App.tamF * 2 : Round(App.tamF * 2 * App.dpi / sis), hs: [], fuente: App.fuente}
        c := papel ? {tx: 0, ac: 0x8A4A00, cod: 0x23409A, fon: 0xF0EDEA} : Md.Colores(Tema.P), e.tx := c.tx, e.ac := c.ac, e.cod := c.cod, e.fon := c.fon
        if (e.ac = e.tx || e.ac = e.cod)
            e.ac ^= 0x010101
        for k in Md.alt
            v := Round(e.fs * k) + (A_Index > 4 ? 7 - A_Index : 0), e.hs.Push(A_Index > 1 && v >= e.hs[-1] ? e.hs[-1] - 1 : v)
        return e
    }
    static Texto(s) {
        s := StrReplace(StrReplace(StrReplace(s, "\", "\\"), "{", "\{"), "}", "\}")
        if !RegExMatch(s, "[^\x20-\x7E]")
            return s
        o := ""
        loop parse s
            c := Ord(A_LoopField), o .= c = 9 ? "\tab " : c > 31 && c < 127 ? A_LoopField : "\u" (c > 32767 ? c - 65536 : c) "?"
        return o
    }
    static Rtf(ls, e) {
        C := (v) => "\red" (v & 255) "\green" (v >> 8 & 255) "\blue" (v >> 16 & 255) ";"
        s := "{\rtf1\ansi\deff0{\fonttbl{\f0 " e.fuente ";}{\f1 Consolas;}}{\colortbl;" C(e.tx) C(e.ac) C(e.cod) C(e.fon) "}\uc1\pard"
        for o in ls {
            s .= A_Index = 1 ? "" : "\par", tm := o.h ? e.hs[o.h] : e.fs
            if !o.r.Length
                s .= "\plain\f0\fs" tm "\cf1 "
            for q in o.r {
                a := q[2]
                s .= "\plain\v0\ul0\highlight0" (o.raw || a & 8 ? "\f1" : "\f0") "\fs" tm (o.raw = 2 || a & 8 ? "\cf3" : a & 16 ? "\cf2\ul" : "\cf1") (a & 8 ? "\highlight4" : "") (a & 1 || o.h ? "\b" : "") (a & 2 ? "\i" : "") (a & 4 ? "\strike" : "") (a & 32 ? "\v" : "") " " this.Texto(q[1])
            }
            if o.HasOwnProp("fila")                         ; el fin del renglón va visible: le da la altura a una fila vacía
                s .= "\plain\v0\f0\fs" tm "\cf1 "
        }
        return s "}"
    }
    ; para la impresora: ahí nadie edita, así que las tablas van como tablas comunes
    static RtfPapel(ls, e, ancho) {
        s := "", cab := "", gr := []
        for o in ls {
            if !o.HasOwnProp("tabla") {
                x := this.Rtf([o], e), k := InStr(x, "\uc1\pard") + 9, cab := SubStr(x, 1, k - 1), s .= "\pard" SubStr(x, k, StrLen(x) - k) "\par"
                continue
            }
            for f in o.tabla {
                cs := this.Celdas(f), d := "\trowd\trgaph90\trleft0", w := ancho // cs.Length, t := ""
                for c in cs {
                    for v in ["t", "l", "b", "r"]
                        d .= "\clbrdr" v "\brdrs\brdrw10"
                    d .= "\cellx" w * A_Index, x := this.Rtf([{r: c, h: 0, raw: 0}], e), k := InStr(x, "\uc1\pard") + 9, cab := SubStr(x, 1, k - 1), t .= SubStr(x, k, StrLen(x) - k) "\cell"
                }
                s .= d "\pard\intbl" t "\row"
            }
        }
        return cab s "\pard}"
    }
    static Manda(h, rtf, modo) {
        st := Buffer(8), NumPut("uint", modo, "uint", 0, st), b := Buffer(StrLen(rtf) + 1), StrPut(rtf, b, "CP0")
        return DllCall("SendMessageW", "ptr", h, "uint", 0x461, "ptr", st, "ptr", b, "ptr")
    }
    static Largo(ls) {
        n := ls.Length - 1
        for o in ls
            for q in o.r
                n += StrLen(q[1])
        return n
    }
    ; reemplaza un tramo por líneas con formato, en un solo paso de deshacer. Devuelve dónde termina
    static Pone(t, a, b, ls) {
        n := this.Largo(ls), v := t.Largo(), m := t.S(0x445, 0, 0)
        t.PonSel(a, b, false), this.Manda(t.h, this.Rtf(ls, t.asp), 3)
        if (t.Largo() = v - (b - a) + n + 1 && t.Rango(a + n, a + n + 1) = "`r")   ; algunas versiones agregan un salto al final
            t.PonSel(a + n, a + n + 1, false), t.Mete("", false)
        t.S(0x445, 0, m), t.sA := Min(t.sA, a), t.sB := Min(t.sB, t.Largo() - a - n), App.Cambio(t)
        return a + n
    }
    static Carga(t, src) {
        di := [], t.asp := this.Aspecto(), t.orig := Map(), st := {cerca: false}, ls := []
        t.origT := Map(), t.cua := [], orl := StrSplit(src, "`r"), i := 0
        while (++i <= orl.Length) {
            l := orl[i]
            if (!st.cerca && (fi := this.LeeMd(orl, i, &fin))) {
                s := ""
                loop fin - i + 1
                    s .= (A_Index = 1 ? "" : "`r") orl[i + A_Index - 1]
                for o in fi
                    ls.Push(o)
                k := this.MdTabla(fi), i := fin
                (t.origT.Has(k)) ? t.origT[k].Push(s) : t.origT[k] := [s]
                continue
            }
            o := this.Analiza(l, st), ls.Push(o)
            if (!o.raw && !((k := this.Escribe(o)) == l))   ; se recuerda cómo estaba escrito, para guardarlo igual
                (t.orig.Has(k)) ? t.orig[k].Push(l) : t.orig[k] := [l]
        }
        t.finT := ls.Length && ls[-1].HasOwnProp("fila")     ; termina en una tabla: se agrega un renglón, que no se guarda
        if (!ls.Length || t.finT)
            ls.Push({r: [], h: 0, raw: 0})
        for o in ls {
            d := ""
            for q in o.r
                d .= q[1]
            di.Push(d)
        }
        t.cl := {l: di, o: ls}, t.todo := false, t.sA := t.sB := 0x7FFFFFFF
        n := this.Largo(ls), t.PonSel(0, -1, false), this.Manda(t.h, this.Rtf(ls, t.asp), 2)
        while (t.Largo() > n && t.Rango(t.Largo() - 1, t.Largo()) = "`r")
            t.PonSel(t.Largo() - 1, t.Largo(), false), t.Mete("", false)
        t.ver++, this.Cuadros(t, true)
    }
    ; ── Leer el formato del editor ──
    static Tramo(t, a, b) {                                 ; atributos de un tramo, o -1 si no es parejo
        e := t.asp
        if t.tom {
            ComCall(24, t.tom, "int", a, "int", b, "ptr*", &rg := 0), ComCall(18, rg, "ptr*", &f := 0)
            ComCall(20, f, "int*", &ne := 0), ComCall(30, f, "int*", &cu := 0), ComCall(52, f, "int*", &ta := 0), ComCall(24, f, "int*", &co := 0), ComCall(26, f, "int*", &oc := 0)
            ObjRelease(f), ObjRelease(rg), U := -9999999
            if (ne = U || cu = U || ta = U || co = U || oc = U)
                return -1
            return oc ? 32 : (ne ? 1 : 0) | (cu ? 2 : 0) | (ta ? 4 : 0) | (co = e.cod ? 8 : co = e.ac ? 16 : 0)
        }
        q := t.Sel, m := t.S(0x445, 0, 0), t.PonSel(a, b, false), cf := this.Cf(t), t.PonSel(q[1], q[2], false), t.S(0x445, 0, m)
        if ((cf.m & 0x4000010B) != 0x4000010B)
            return -1
        return cf.e & 0x100 ? 32 : cf.e & 1 | cf.e & 2 | (cf.e & 8 ? 4 : 0) | (cf.c = e.cod ? 8 : cf.c = e.ac ? 16 : 0)
    }
    static Cf(t) {                                          ; formato de la selección o del cursor
        cf := Buffer(116, 0), NumPut("uint", 116, cf), t.S(0x43A, 1, cf.Ptr)
        return {m: NumGet(cf, 4, "uint"), e: NumGet(cf, 8, "uint"), z: NumGet(cf, 12, "int"), c: NumGet(cf, 20, "uint")}
    }
    static Nivel(t, a) {                                    ; nivel de título de una línea, por su tamaño
        if t.tom
            ComCall(24, t.tom, "int", a, "int", a + 1, "ptr*", &rg := 0), ComCall(18, rg, "ptr*", &f := 0), ComCall(46, f, "float*", &z := 0), ObjRelease(f), ObjRelease(rg)
        else
            q := t.Sel, m := t.S(0x445, 0, 0), t.PonSel(a, a + 1, false), z := this.Cf(t).z / 20, t.PonSel(q[1], q[2], false), t.S(0x445, 0, m)
        return this.NivelDe(t, z * 2)
    }
    static NivelDe(t, fs) {
        for v in t.asp.hs
            if (Abs(v - fs) < 0.6 && Abs(t.asp.fs - fs) >= 0.6)
                return A_Index
        return 0
    }
    static Segs(t, a, l) {
        r := [], i := 1
        while (p := InStr(l, this.A, true, i)) {
            if !(z := InStr(l, this.Z, true, p))
                break
            this.Parte(t, a + i - 1, a + p - 1, r), r.Push([SubStr(l, p, z - p + 1), 32]), i := z + 1
        }
        this.Parte(t, a + i - 1, a + StrLen(l), r)
        for q in r
            if (q.Length = 3)
                q[1] := SubStr(l, q[1] - a + 1, q[3] - q[1])
        for q in r                                          ; un emoji ocupa dos lugares: nunca queda partido entre dos tramos
            if (A_Index < r.Length && q[1] != "" && (NumGet(StrPtr(q[1]), (StrLen(q[1]) - 1) * 2, "ushort") & 0xFC00) = 0xD800)
                r[A_Index + 1][1] := SubStr(q[1], -1) r[A_Index + 1][1], q[1] := SubStr(q[1], 1, -1)
        return this.Une(r)
    }
    static Parte(t, a, b, r) {
        if (b <= a)
            return
        v := this.Tramo(t, a, b)
        if (v = -1 && b - a > 1)
            m := (a + b) // 2, this.Parte(t, a, m, r), this.Parte(t, m, b, r)
        else
            r.Push([a, Max(0, v), b])
    }
    static Linea1(t, a, l, st) {                            ; una línea del editor, con sus tramos
        if (this.EsFila(l) && (k := this.Marcado(l))) {
            r := [[RTrim(SubStr(l, 1, k), this.W), 32], [this.W, 0]]
            for q in this.Segs(t, a + k, SubStr(l, k + 1))
                r.Push(q)
            return {r: r, h: 0, raw: 0, fila: true}
        }
        if RegExMatch(l, this.reCer)
            return (st.cerca := !st.cerca, {r: [[l, 0]], h: 0, raw: 2})
        if (st.cerca || RegExMatch(l, this.reTab))
            return {r: l = "" ? [] : [[l, 0]], h: 0, raw: st.cerca ? 2 : 1}
        if (l = "")
            return {r: [], h: 0, raw: 0}
        h := this.Nivel(t, a), r := this.Segs(t, a, l)
        if h
            for q in r
                q[2] &= ~1
        return {r: this.Une(r), h: h, raw: 0}
    }
    static Cerca(t, a) {                                    ; ¿la posición está dentro de un bloque de código?
        StrReplace(RegExReplace("`r" SubStr(t.Texto, 1, a), "\r[ \t]*(``````|~~~)", Chr(1)), Chr(1), "", , &k)
        return {cerca: k & 1}
    }
    static Lineas(t, a, b) {
        ls := [], p := a, st := a ? this.Cerca(t, a) : {cerca: false}
        for l in StrSplit(SubStr(t.Texto, a + 1, b - a), "`r")
            ls.Push(this.Linea1(t, p, l, st)), p += StrLen(l) + 1
        return ls
    }
    static Junto(t) {
        s := ""
        for d in t.cl.l
            s .= (A_Index = 1 ? "" : "`r") d
        return s
    }
    ; todas las líneas. Solo vuelve a leer del editor las que cambiaron desde la última vez
    static Todas(t) {
        tx := t.Texto, nu := StrSplit(tx, "`r"), c := t.cl, p := 0, f := 0, ls := []
        if !nu.Length
            nu.Push("")
        n := nu.Length
        if (c && !t.todo) {
            vi := c.l, v := vi.Length, m := Min(n, v), k := 0
            while (p < m && vi[p + 1] == nu[p + 1] && k + StrLen(nu[p + 1]) < t.sA)
                p++, k += StrLen(nu[p]) + 1
            k := 0
            while (f < m - p && vi[v - f] == nu[n - f] && k + StrLen(nu[n - f]) < t.sB)
                f++, k += StrLen(nu[n - f + 1]) + 1
            if !(p = n && n = v)
                p := Max(0, p - 1), f := Max(0, f - 1)
            loop v - f - p
                if (vi[p + A_Index] ~= this.reCer)
                    p := f := 0
            loop n - f - p
                if (nu[p + A_Index] ~= this.reCer)
                    p := f := 0
        }
        st := {cerca: false}, a := 0
        for l in nu {
            if (A_Index <= p)
                ls.Push(c.o[A_Index]), l ~= this.reCer ? st.cerca := !st.cerca : 0
            else if (A_Index > n - f)
                ls.Push(c.o[c.o.Length - (n - A_Index)])
            else
                ls.Push(this.Linea1(t, a, l, st))
            a += StrLen(l) + 1
        }
        t.cl := {l: nu, o: ls}, t.todo := false, t.sA := t.sB := 0x7FFFFFFF
        return ls
    }
    static Fuente(t, a := 0, b := -1) {                     ; el Markdown que se guarda
        s := "", us := Map(), todo := b < 0, ls := todo ? this.Todas(t) : this.Lineas(t, a, b), n := ls.Length, fi := []
        if (todo && t.finT && n > 1 && !ls[n].r.Length && ls[n - 1].HasOwnProp("fila"))
            n--                                             ; el renglón que se había agregado
        for o in ls {
            if (A_Index > n)
                break
            if o.HasOwnProp("fila") {
                fi.Push(o)
                if (A_Index < n && ls[A_Index + 1].HasOwnProp("fila"))
                    continue
                k := this.MdTabla(fi), i := A_Index - fi.Length, fi := []
                if t.origT.Has(k)
                    us["T" k] := Min(us.Get("T" k, 0) + 1, t.origT[k].Length), k := t.origT[k][us["T" k]]
                s .= (i = 0 ? "" : "`r") k
                continue
            }
            try k := this.Escribe(o)
            catch {                                         ; pase lo que pase, el texto se guarda: a lo sumo, esa línea sin formato
                k := ""
                for q in o.r
                    k .= q[2] & 32 ? "" : q[1]
            }
            if (!o.raw && t.orig.Has(k))
                us[k] := Min(us.Get(k, 0) + 1, t.orig[k].Length), k := t.orig[k][us[k]]
            s .= (A_Index = 1 ? "" : "`r") k
        }
        return s
    }
    static Visto(s) => RegExReplace(RegExReplace(s, this.A "[^" this.Z "]*" this.Z), this.M "[^" this.N "]*" this.N "?|[" this.N this.W "]")   ; texto sin las direcciones ocultas
    ; ── Cambios de texto que conservan el formato de cada línea ──
    static Cambia(t, a, b, s, limpio := false) {
        q := App.Lineas(t), p1 := Min(q[1], t.Inicio(a)), p2 := Max(q[2], t.Fin(b)), pool := Map(), ls := [], st := this.Cerca(t, a)
        if !limpio
            for o in this.Lineas(t, p1, p2) {
                d := ""
                for x in o.r
                    d .= x[1]
                if o.HasOwnProp("fila") {
                    pool[d] := o
                    continue
                }
                if !pool.Has(d)
                    pool[d] := o
                if !pool.Has(c := Trim(d, " `t"))
                    pool[c] := {r: this.Recorta(o.r), h: o.h, raw: o.raw}
            }
        for l in StrSplit(s, "`r") {
            if RegExMatch(l, this.reCer)
                st.cerca := !st.cerca, ls.Push({r: [[l, 0]], h: 0, raw: 2})
            else if (st.cerca || RegExMatch(l, this.reTab))
                ls.Push({r: l = "" ? [] : [[l, 0]], h: 0, raw: st.cerca ? 2 : 1})
            else if (pool.Has(l) && !pool[l].raw)
                ls.Push(pool[l])
            else if (l != "" && pool.Has(c := Trim(l, " `t")) && c != "" && !pool[c].raw) {
                RegExMatch(l, "^[ \t]*", &g), r := [[g[0], 0]]
                for x in pool[c].r
                    r.Push(x)
                r.Push([SubStr(l, g.Len + StrLen(c) + 1), 0]), ls.Push({r: this.Une(r), h: pool[c].h, raw: 0})
            } else
                ls.Push({r: l = "" ? [] : [[l, 0]], h: 0, raw: 0})
        }
        if !ls.Length
            ls.Push({r: [], h: 0, raw: 0})
        return this.Pone(t, a, b, ls)
    }
    static Recorta(r) {
        o := []
        for x in r
            o.Push([x[1], x[2]])
        if o.Length
            o[1][1] := LTrim(o[1][1], " `t"), o[-1][1] := RTrim(o[-1][1], " `t")
        return this.Une(o)
    }
    static Mapea(t, a, b, fn) {                             ; cambia letras sin tocar formato ni direcciones
        ls := this.Lineas(t, a, b)
        for o in ls
            for x in o.r
                if !(x[2] & 32)
                    x[1] := fn(x[1])
        return this.Pone(t, a, b, ls)
    }
    ; ── Formato en el cursor o la selección ──
    static Pon(t, mas, ef, alto := 0, color := 0, cara := "", fon := 0) {
        cf := Buffer(116, 0), NumPut("uint", 116, "uint", mas, "uint", ef, "int", alto, "int", 0, "uint", color, "uchar", 1, cf)
        if (cara != "")
            StrPut(SubStr(cara, 1, 31), cf.Ptr + 26, 32, "UTF-16")
        NumPut("uint", fon, cf, 96), t.S(0x444, 1, cf.Ptr)
    }
    static Cuerpo(t) => (this.Pon(t, 0xE400010F, 0x04000000, t.asp.fs * 10, t.asp.tx, t.asp.fuente), t.pend := true)   ; lo próximo que se escriba sale normal
    static Estado(t) {
        c := this.Cf(t), h := c.m & 0x80000000 ? this.NivelDe(t, c.z / 10) : 0, co := c.m & 0x40000000 ? c.c : -1
        return {b: !h && c.m & 1 && c.e & 1 ? 1 : 0, i: c.m & 2 && c.e & 2 ? 1 : 0, s: c.m & 8 && c.e & 8 ? 1 : 0, c: co = t.asp.cod ? 1 : 0, l: co = t.asp.ac ? 1 : 0, h: h}
    }
    static Alterna(t, k) {
        q := t.Sel, v := this.Estado(t), e := t.asp
        if (RegExMatch(t.Rango(i := t.Inicio(q[1]), t.Fin(q[1])), this.reTab) || this.Cerca(t, i).cerca)
            return App.Aviso("Adentro de un bloque de código no hay formato")
        if (k = "**" && v.h)
            return App.Aviso("Los títulos ya van en negrita")
        switch k {
            case "**": this.Pon(t, 1, v.b ? 0 : 1)
            case "*": this.Pon(t, 2, v.i ? 0 : 2)
            case "~~": this.Pon(t, 8, v.s ? 0 : 8)
            case "cod":
                if InStr(t.Rango(q[1], q[2]), "`r")
                    return Md.Codigo()
                (v.c) ? this.Pon(t, 0x64000000, 0x04000000, 0, e.tx, e.fuente) : this.Pon(t, 0x64000007, 0, 0, e.cod, "Consolas", e.fon)
        }
        if (q[1] = q[2])
            t.pend := true
        else
            App.Cambio(t)
    }
    static Titulo(t, n) {
        q := t.Sel, r := App.Lineas(t), e := t.asp, z := (n ? e.hs[n] : e.fs) * 10
        if (r[1] = r[2]) {
            this.Pon(t, 0x80000001, n ? 1 : 0, z), t.pend := true
            return
        }
        m := t.S(0x445, 0, 0), t.PonSel(r[1], r[2], false), this.Pon(t, 0x80000001, n ? 1 : 0, z), t.PonSel(q[1], q[2], false), t.S(0x445, 0, m), App.Cambio(t)
    }
    ; antes de escribir: después de un enlace, el texto nuevo no tiene que heredar lo oculto
    static Prepara(t) {
        if (InStr(t.Texto, this.M, true)) {                  ; en una tabla: nunca antes de la marca, ni pisando celdas
            this.VaciaSel(t)
            if ((q := t.Sel)[1] = q[2] && (e := this.EnFila(t)) && q[1] <= e.m) {
                if (q[1] < e.m)
                    t.PonSel(e.m)
                if (!t.pend || this.Cf(t).e & 0x100)        ; al lado de la marca oculta, lo nuevo se escribe visible
                    this.Cuerpo(t)
            }
        }
        q := t.Sel
        if (q[1] = q[2] && q[1] && !t.pend && t.Rango(q[1] - 1, q[1]) == this.Z)
            this.Pon(t, 0x40000104, 0, 0, t.asp.tx)
        t.pend := false
    }
    static Grupo(t, si) {                                   ; varios cambios, un solo Ctrl+Z
        if t.tom
            try ComCall(si ? 20 : 21, t.tom, "int")
    }
    ; cambia solo el principio de cada línea. fn(prefijo, resto, número) devuelve el prefijo nuevo
    static Prefijos(t, fn, conTit := true) {
        if (conTit && t.Largo())
            this.SinTitulo(t)
        q := t.Sel, r := App.Lineas(t), ls := StrSplit(t.Rango(r[1], r[2]), "`r"), k := 0, cam := [], p := r[1]
        if !ls.Length
            ls.Push("")
        for l in ls {
            RegExMatch(l, this.rePre, &g)
            if (!conTit && l != "" && this.Nivel(t, p)) {
                p += StrLen(l) + 1                          ; un título no lleva margen
                continue
            }
            if (l != "" || ls.Length = 1) {
                k++, x := fn(g, l, k)
                if !(x == g[0])
                    cam.Push([p, g.Len, x])
            }
            p += StrLen(l) + 1
        }
        if !cam.Length
            return
        a := q[1], b := q[2], i := cam.Length, m := t.S(0x445, 0, 0), t.Dibujo(false), this.Grupo(t, true)
        while i > 0 {
            c := cam[i--], d := StrLen(c[3]) - c[2], t.PonSel(c[1], c[1] + c[2], false), t.Mete(c[3])
            if (c[3] != "")
                t.PonSel(c[1], c[1] + StrLen(c[3]), false), this.Pon(t, 0x4000000F, 0, 0, t.asp.tx)
            if (a >= c[1])
                a := Max(c[1] + StrLen(c[3]), a + d)
            if (b >= c[1])
                b := Max(c[1] + StrLen(c[3]), b + d)
        }
        this.Grupo(t, false), t.Dibujo(true), t.S(0x445, 0, m), DllCall("InvalidateRect", "ptr", t.h, "ptr", 0, "int", 1), t.PonSel(a, b), App.Cambio(t)
    }
    static Lista(t, tipo) {
        r := App.Lineas(t), ya := r[2] > r[1]
        for l in StrSplit(t.Rango(r[1], r[2]), "`r")
            RegExMatch(l, this.rePre, &g), ya := ya && (l = "" || (tipo = "num" ? g[5] != "" : tipo = "vin" ? g[4] = "•" : g[4] = "☐" || g[4] = "☑"))
        this.Prefijos(t, (g, l, k) => (g[1] g[2] g[3] (ya ? "" : tipo = "num" ? k ". " : tipo = "vin" ? "• " : "☐ ")))
    }
    static Sangra(t, r, s, n, m, quita) {                    ; solo agrega o saca el margen de cada línea
        this.Prefijos(t, (g, l, k) => quita ? RegExReplace(g[0], "^(\t| {1," App.tabN "})") : m g[0], false)
    }
    static SinTitulo(t) {                                   ; una lista o cita no puede ser título a la vez
        r := App.Lineas(t), p := r[1], hay := false
        for l in StrSplit(t.Rango(r[1], r[2]), "`r")
            hay := hay || l != "" && this.Nivel(t, p), p += StrLen(l) + 1
        if hay
            this.Titulo(t, 0)
    }
    static Cita(t) => this.Prefijos(t, (g, l, k) => g[2] != "" ? g[1] SubStr(g[0], g.Len[1] + g.Len[2] + 1) : "▌ " g[0])
    static Tilda(t) {
        q := t.Sel, i := t.Inicio(q[2]), l := t.Rango(i, t.Fin(q[2]))
        if !(p := RegExMatch(l, "^\s*(?:▌ ?)*\s*(?:\d+[.)] )?\K[☐☑](?= )"))
            return this.Lista(t, "tarea")
        t.PonSel(i + p - 1, i + p, false), t.Mete(SubStr(l, p, 1) = "☐" ? "☑" : "☐"), t.PonSel(q[1], q[2])
    }
    static Enlace(t) {
        q := t.Sel, x := this.Visto(t.Rango(q[1], q[2]))
        if InStr(x, "`r")
            return App.Aviso("Seleccioná texto de una sola línea")
        u0 := ""
        if (q[1] = q[2] && (e := this.EnlaceEn(t, q[1])))
            q := [e.a, e.b], x := e.tx, u0 := e.u
        App.eds["url"] := Ed(u0 != "" ? u0 : RegExMatch(x, "^https?://\S+$") ? x : RegExMatch(p := Trim(SubStr(A_Clipboard, 1, 2000), " `t`r`n"), "^https?://\S+$") ? p : "https://"), c := App.eds["url"], c.a := 0
        pone() {
            u := StrReplace(Trim(App.eds["url"].t), " ", "%20")
            if (u = "" || u = "https://")
                return
            v := x = "" ? RegExReplace(RegExReplace(u, "i)^https?://(www\.)?"), "/$") : x
            f := this.Pone(t, q[1], q[2], [{r: [[v, 16], [this.A u this.Z, 32]], h: 0, raw: 0}]), t.PonSel(f), this.Cuerpo(t)
        }
        App.Pregunta(u0 = "" ? "Insertar un enlace" : "Cambiar el enlace", x = "" ? "Pegá la dirección:" : "Dirección para «" (StrLen(x) > 40 ? SubStr(x, 1, 40) "…" : x) "»:", [[u0 = "" ? "Insertar" : "Cambiar", pone], ["Cancelar", 0]], "url")
    }
    static EnlaceEn(t, cp) {                                ; el enlace que contiene esa posición
        i := t.Inicio(cp), l := t.Rango(i, t.Fin(cp)), p := 1
        while (a := InStr(l, this.A, true, p)) {
            if !(z := InStr(l, this.Z, true, a))
                return 0
            k := i + a - 1
            while (k > i && this.Tramo(t, k - 1, k) & 16 && this.Tramo(t, k - 1, k) != 32)
                k--
            if (cp >= k && cp <= i + z)
                return {a: k, b: i + z, tx: t.Rango(k, i + a - 1), u: SubStr(l, a + 1, z - a - 1)}
            p := z + 1
        }
        return 0
    }
    static Separa(t) {
        f := t.Fin(t.Sel[2]), v := t.Inicio(f) = f, z := {r: [], h: 0, raw: 0}, ls := v ? [] : [z, z]
        ls.Push({r: [[this.hr, 0]], h: 0, raw: 0}, z), p := this.Pone(t, f, f, ls), t.PonSel(p), this.Cuerpo(t)
    }
    static Limpia(t) {
        r := App.Lineas(t), q := t.Sel
        if (q[1] = q[2] || InStr(t.Rango(q[1], q[2]), "`r")) {
            s := ""
            for l in StrSplit(this.Visto(t.Rango(r[1], r[2])), "`r")
                s .= (A_Index = 1 ? "" : "`r") RegExReplace(l, this.rePre, "$1$3")
        } else
            r := q, s := this.Visto(t.Rango(q[1], q[2]))
        f := this.Cambia(t, r[1], r[2], s, true), t.PonSel(q[1] = q[2] ? f : r[1], f), (q[1] = q[2]) ? this.Cuerpo(t) : 0
    }
    ; ── Teclas ──
    static Enter(t) {
        q := t.Sel, i := t.Inicio(q[1]), l := t.Rango(i, q[1]), fin := t.Fin(q[2]) = q[2]
        if this.EnterFila(t)
            return true
        if this.Cerca(t, i).cerca
            return false
        if (l = "---" && fin)
            return (t.PonSel(i, q[2], false), this.Separa2(t, i, q[2]), true)
        if (RegExMatch(l, this.rePre, &g) && (g[2] g[4] g[5]) != "") {
            if (g.Len = StrLen(l) && fin)                   ; renglón vacío: termina la lista
                return (t.PonSel(i, q[2], false), t.Mete(""), true)
            sig := g[1] g[2] g[3] (g[4] = "" ? "" : g[4] = "•" ? "• " : "☐ ") (g[5] = "" ? "" : Integer(RegExReplace(g[5], "\D")) + 1 SubStr(g[5], -1) " " (g[6] = "" ? "" : "☐ "))
            this.Prepara(t), t.Mete("`r" sig), t.S(0xB7)
            return true
        }
        if (l != "" && fin && (this.Nivel(t, i) || RegExMatch(l, this.reTab) || SubStr(l, -1) == this.Z)) {
            t.Mete("`r"), this.Cuerpo(t), t.S(0xB7)          ; después de un título se sigue en texto normal
            return true
        }
        return false
    }
    static Separa2(t, a, b) => (p := this.Pone(t, a, b, [{r: [[this.hr, 0]], h: 0, raw: 0}, {r: [], h: 0, raw: 0}]), t.PonSel(p), this.Cuerpo(t))
    static Borra(t, adel) {                                 ; Retroceso y Supr al lado de una dirección oculta
        if (InStr(t.Texto, this.M, true) && this.BorraFila(t, adel))
            return true
        q := t.Sel
        if (q[1] != q[2])
            return false
        if (!adel && q[1] && t.Rango(q[1] - 1, q[1]) == this.Z) {
            if !(e := this.EnlaceEn(t, q[1]))
                return false
            n := StrLen(e.tx)
            if (n <= 1)
                return (t.PonSel(e.a, e.b, false), t.Mete(""), true)
            k := (NumGet(StrPtr(e.tx), (n - 1) * 2, "ushort") & 0xFC00) = 0xDC00 ? 2 : 1
            t.PonSel(e.a + n - k, e.a + n, false), t.Mete(""), t.PonSel(e.b - k)
            return true
        }
        if (adel && t.Rango(q[1], q[1] + 1) == this.A) {
            p := q[1] + InStr(t.Rango(q[1], t.Fin(q[1])), this.Z, true)
            t.PonSel(p, p + 1, false), t.Mete(""), t.PonSel(p)
            return true
        }
        return false
    }
    ; al escribir Markdown a mano también se convierte. Devuelve true si la letra ya se usó
    static Letra(t, c) {
        q := t.Sel
        if (q[1] != q[2] || !InStr(" *_~``", c) || c = " " && this.EnFila(t)) {
            this.Prepara(t)
            return false
        }
        i := t.Inicio(q[1])
        if (e := this.EnFila(t))
            i := this.Celda(t, e.a, e.c)[1]
        l := t.Rango(i, q[1])
        if (l = "" || this.Cerca(t, i).cerca || RegExMatch(l, "^\s*\|"))
            return (this.Prepara(t), false)
        if (c = " ") {
            if RegExMatch(l, "^#{1,6}$")
                return (t.PonSel(i, q[1], false), t.Mete(""), this.Titulo(t, StrLen(l)), true)
            if RegExMatch(l, "^(\s*)(?:([-*+])|(>)|(?:[-*+•] ?)?\[([ xX]?)\])$", &g)
                return (t.PonSel(i, q[1], false), t.Mete(g[1] (g[2] != "" ? "• " : g[3] != "" ? "▌ " : g[4] ~= "[xX]" ? "☑ " : "☐ ")), true)
        } else
            for v in [["\*\*(?=[^\s*])([^*]+)(?<!\s)\*\*$", 1], ["(?<!\*)\*(?=[^\s*])([^*]+)(?<!\s)\*$", 2], ["(?<![\w_])__(?=[^\s_])([^_]+)(?<!\s)__$", 1], ["(?<![\w_])_(?=[^\s_])([^_]+)(?<!\s)_$", 2], ["~~(?=[^\s~])([^~]+)(?<!\s)~~$", 4], ["(?<!``)``([^``]+)``$", 8]]
                if (p := RegExMatch(l c, v[1], &g)) && !InStr(g[0], this.A) {
                    f := this.Pone(t, i + p - 1, q[1], [{r: [[g[1], v[2]]], h: 0, raw: 0}]), t.PonSel(f), this.Cuerpo(t)
                    return true
                }
        this.Prepara(t)
        return false
    }
    static Pega(t, solo) {
        s := StrReplace(StrReplace(A_Clipboard, "`r`n", "`r"), "`n", "`r"), q := t.Sel
        if (s = "")
            return
        s := RegExReplace(s, "[" this.A this.Z this.M this.N this.W "]")
        if this.EnFila(t) {                                 ; en una celda entra todo en un renglón
            this.Prepara(t), t.Mete(Trim(RegExReplace(s, "[\r\t]+", " ")))
            return
        }
        if (!solo && !this.Cerca(t, t.Inicio(q[1])).cerca && RegExMatch(s, "m`r)^#{1,6} \S|^\s*[-*+] \S|^\s*\d+[.)] \S|^\s*(``````|>)|\*\*\S|\]\(https?:|~~\S|^\|.*\|$")) {
            st := {cerca: false}, ls := []
            orl := StrSplit(s, "`r"), i := 0
            while (++i <= orl.Length)
                if (!st.cerca && (fi := this.LeeMd(orl, i, &fin))) {
                    for o in fi
                        ls.Push(o)
                    i := fin
                } else
                    ls.Push(this.Analiza(orl[i], st))
            if (ls[-1].HasOwnProp("fila") && t.Fin(q[2]) = t.Largo())
                ls.Push({r: [], h: 0, raw: 0})
            if (ls[1].HasOwnProp("fila") && t.Inicio(q[1]) != q[1])
                ls.InsertAt(1, {r: [], h: 0, raw: 0})
            t.PonSel(this.Pone(t, q[1], q[2], ls)), this.Cuadros(t, true)
            return
        }
        this.Prepara(t), t.Mete(s)
    }
    ; copia texto común y además HTML, para que en Word o en un correo se pegue con formato
    static Copia(t, a, b) {
        A_Clipboard := StrReplace(this.Visto(t.Rango(a, b)), "`r", "`r`n"), this.Todas(t)
        h := Md.Html(this.Fuente(t, a, b), ""), h := SubStr(h, InStr(h, "<body>") + 7), h := SubStr(h, 1, InStr(h, "</body>") - 1)
        ca := "Version:0.9`r`nStartHTML:{:010}`r`nEndHTML:{:010}`r`nStartFragment:{:010}`r`nEndFragment:{:010}`r`n", i1 := "<html><body>`r`n<!--StartFragment-->", i2 := "<!--EndFragment-->`r`n</body></html>"
        n0 := StrLen(Format(ca, 0, 0, 0, 0)), n1 := n0 + StrLen(i1), n2 := n1 + StrPut(h, "UTF-8") - 1, s := Format(ca, n0, n2 + StrLen(i2), n1, n2) i1 h i2
        if !DllCall("OpenClipboard", "ptr", App.hwnd)
            return
        n := StrPut(s, "UTF-8"), m := DllCall("GlobalAlloc", "uint", 2, "ptr", n, "ptr"), StrPut(s, DllCall("GlobalLock", "ptr", m, "ptr"), "UTF-8"), DllCall("GlobalUnlock", "ptr", m)
        DllCall("SetClipboardData", "uint", DllCall("RegisterClipboardFormatW", "wstr", "HTML Format", "uint"), "ptr", m), DllCall("CloseClipboard")
    }
    ; ══ Tablas ══
    ; Cada fila es un renglón: una marca oculta y las celdas separadas por tabulaciones. La cuadrícula se dibuja encima.
    ; La marca de la primera fila guarda la alineación de cada columna.
    static M := Chr(0xE003), N := Chr(0xE004), W := Chr(0x200B), reSep := "^\s*\|(?:\s*:?-+:?\s*\|)+\s*$", aire := 150, borde := 100
    static EsFila(l) => SubStr(l, 1, 1) == this.M
    static Marcado(l) => (p := InStr(l, this.N, true)) && SubStr(l, p + 1, 1) == this.W ? p + 1 : p              ; largo de la marca
    static Fila(celdas, al := "") {
        r := [[this.M al this.N, 32], [this.W, 0]]                ; el carácter sin ancho le da altura a una fila vacía
        for c in celdas {
            if (A_Index > 1)
                r.Push(["`t", 0])
            for q in c
                r.Push([q[1], q[2]])
        }
        return {r: this.UneF(r), h: 0, raw: 0, fila: true}
    }
    static UneF(r) {
        o := []
        for q in r
            if (q[1] != "")
                o.Push([q[1], q[2]])
        return o
    }
    static Celdas(o) {                                      ; tramos de cada celda
        cs := [[]]
        for q in o.r {
            if (q[2] & 32 && SubStr(q[1], 1, 1) == this.M)
                continue
            if (q[2] & 32) {
                cs[-1].Push(q)
                continue
            }
            for p in StrSplit(StrReplace(q[1], this.W), "`t") {
                if (A_Index > 1)
                    cs.Push([])
                if (p != "")
                    cs[-1].Push([p, q[2]])
            }
        }
        return cs
    }
    static Alin(s) {                                        ; "i,,d" → ["i", "", "d"]
        al := []
        for x in StrSplit(s, ",")
            al.Push(x)
        return al
    }
    static JuntaAl(al) {
        s := ""
        for x in al
            s .= (A_Index = 1 ? "" : ",") x
        return s
    }
    static MdTabla(filas) {                                 ; filas del editor → Markdown
        n := 1, g := filas[1].r[1][1], al := this.Alin(SubStr(g, 2, StrLen(g) - 2)), r := []
        for o in filas {
            cs := this.Celdas(o), f := [], n := Max(n, cs.Length)
            for c in cs
                f.Push(this.EscribeCel(c))
            r.Push(f)
        }
        while (al.Length < n)
            al.Push("")
        while (al.Length > n)
            al.Pop()
        return Md.Arma(r, al)
    }
    static EscribeCel(c) {
        try return RegExReplace(Trim(this.Escribe({r: c, h: 0, raw: 0})), "(?<!\\)\|", "\|")
        s := ""
        for q in c
            s .= q[2] & 32 ? "" : q[1]
        return StrReplace(s, "|", "\|")
    }
    static LeeMd(ls, i, &fin) {                             ; ¿empieza una tabla en la línea i?
        fin := i
        if (i >= ls.Length || !RegExMatch(ls[i], this.reTab) || !RegExMatch(ls[i + 1], this.reSep))
            return 0
        al := [], n := 0, cr := [], fin := i + 1
        for x in Md.Celdas(ls[i + 1])
            al.Push((SubStr(x, 1, 1) = ":" ? "i" : "") (SubStr(x, -1) = ":" ? "d" : ""))
        k := i
        while (k <= ls.Length && RegExMatch(ls[k], this.reTab)) {
            if (k != i + 1)
                cr.Push(Md.Celdas(ls[k])), n := Max(n, cr[-1].Length), fin := Max(fin, k)
            k++
        }
        if (n > 30)
            return 0
        while (al.Length < n)
            al.Push("")
        filas := []
        for f in cr {
            cs := []
            loop n {
                c := []
                if (f.Length >= A_Index && f[A_Index] != "")
                    this.Inline(StrReplace(StrReplace(f[A_Index], "\|", "|"), "`t", " "), 0, c)
                cs.Push(this.Une(c))
            }
            filas.Push(this.Fila(cs, A_Index = 1 ? this.JuntaAl(al) : ""))
        }
        return filas
    }
    ; ── Dónde está el cursor ──
    static EnFila(t, cp := -1) {                            ; {a: inicio, m: fin de la marca, z: fin, c: celda} o 0
        cp := cp < 0 ? t.Sel[2] : cp, i := t.Inicio(cp), l := t.Rango(i, t.Fin(cp))
        if !this.EsFila(l)
            return 0
        m := i + this.Marcado(l), StrReplace(t.Rango(m, Max(m, cp)), "`t", "", , &c)
        return {a: i, m: m, z: i + StrLen(l), c: c + 1, l: l}
    }
    static Toca(t) {                                        ; ¿la selección toca alguna fila?
        r := App.Lineas(t)
        return InStr(t.Rango(r[1], r[2]), this.M, true)
    }
    static Celda(t, a, c) {                                 ; [principio, fin] de la celda c de la fila que empieza en a
        l := t.Rango(a, t.Fin(a)), p := this.Marcado(l) + 1
        loop c - 1 {
            if !(k := InStr(l, "`t", true, p))
                break
            p := k + 1
        }
        z := InStr(l, "`t", true, p)
        return [a + p - 1, a + (z ? z - 1 : StrLen(l))]
    }
    static TablaEn(t) {
        if !(e := this.EnFila(t))
            return 0
        a := e.a, f := 1
        while (a > 0 && this.EsFila(t.Rango(p := t.Inicio(a - 1), a)))
            a := p, f++
        b := e.z, n := t.Largo()
        while (b < n && this.EsFila(t.Rango(b + 1, b + 2)))
            b := t.Fin(b + 1)
        cel := [], nc := 1, al := []
        for o in this.Lineas(t, a, b) {
            cs := this.Celdas(o), nc := Max(nc, cs.Length), cel.Push(cs)
            if (A_Index = 1)
                g := o.r[1][1], al := this.Alin(SubStr(g, 2, StrLen(g) - 2))
        }
        for cs in cel
            while (cs.Length < nc)
                cs.Push([])
        while (al.Length < nc)
            al.Push("")
        return {a: a, b: b, f: f, c: Min(e.c, nc), cel: cel, al: al, n: nc}
    }
    static PonTabla(t, a, b, q, f, c, antes := 0) {     ; escribe la tabla y deja el cursor en la fila f, celda c
        ls := []
        loop antes
            ls.Push({r: [], h: 0, raw: 0})
        for cs in q.cel
            ls.Push(this.Fila(cs, A_Index = 1 ? this.JuntaAl(q.al) : ""))
        if (b >= t.Largo())                                 ; siempre queda un renglón debajo para poder salir
            ls.Push({r: [], h: 0, raw: 0})
        this.Pone(t, a, b, ls), p := a + antes
        loop f - 1
            p := t.Fin(p) + 1
        this.Cuadros(t, true), x := this.Celda(t, p, c), t.PonSel(x[1], x[2])
        if (x[1] = x[2])
            this.Cuerpo(t)
    }
    static Inserta(t, f, c) {
        if this.EnFila(t)
            return App.Aviso("El cursor ya está adentro de una tabla")
        if this.Cerca(t, t.Inicio(t.Sel[2])).cerca
            return App.Aviso("Adentro de un bloque de código no se puede")
        q := {cel: [], al: []}
        loop c
            q.al.Push("")
        loop f {
            x := []
            loop c
                x.Push([])
            q.cel.Push(x)
        }
        z := t.Fin(t.Sel[2]), i := t.Inicio(z), v := i = z
        this.PonTabla(t, z, z, q, 1, 1, !v ? 2 : i && t.Inicio(i - 1) != i - 1 ? 1 : 0)   ; un renglón libre arriba
    }
    static Modifica(t, op) {
        if !(q := this.TablaEn(t))
            return App.Aviso("Poné el cursor adentro de una tabla")
        f := q.f, c := q.c
        switch op {
            case "fila", "filaa":
                if (q.cel.Length >= 500)
                    return App.Aviso("La tabla llegó al máximo de filas")
                x := []
                loop q.n
                    x.Push([])
                f += op = "fila", q.cel.InsertAt(f, x)
            case "col", "cola":
                if (q.n >= 20)
                    return App.Aviso("La tabla llegó al máximo de 20 columnas")
                c += op = "col", q.al.InsertAt(c, "")
                for cs in q.cel
                    cs.InsertAt(c, [])
            case "-fila":
                if (q.cel.Length = 1)
                    return this.QuitaTabla(t, q)
                q.cel.RemoveAt(f), f := Min(f, q.cel.Length)
            case "-col":
                if (q.n = 1)
                    return this.QuitaTabla(t, q)
                for cs in q.cel
                    cs.RemoveAt(c)
                q.al.RemoveAt(c), c := Min(c, q.n - 1)
            case "-tabla": return this.QuitaTabla(t, q)
        }
        this.PonTabla(t, q.a, q.b, q, f, c)
    }
    static QuitaTabla(t, q) => (this.Pone(t, q.a, q.b, [{r: [], h: 0, raw: 0}]), t.PonSel(q.a), this.Cuadros(t, true), this.Cuerpo(t))
    ; ── Teclas adentro de una fila. Devuelven true si ya se usaron ──
    static TabFila(t, atras) {
        if !(e := this.EnFila(t))
            return false
        StrReplace(e.l, "`t", "", , &n), n++, a := e.a, c := e.c + (atras ? -1 : 1)
        if (c > n) {
            if !this.EsFila(t.Rango(e.z + 1, e.z + 2))
                return (this.Modifica(t, "fila"), x := this.Celda(t, t.Inicio(t.Sel[2]), 1), t.PonSel(x[1], x[2]), true)
            a := e.z + 1, c := 1
        } else if (c < 1) {
            if !(a && this.EsFila(t.Rango(p := t.Inicio(a - 1), a)))
                return true
            a := p, StrReplace(t.Rango(p, t.Fin(p)), "`t", "", , &n), c := n + 1
        }
        x := this.Celda(t, a, c), t.PonSel(x[1], x[2])
        return true
    }
    static EnterFila(t) {                                   ; baja a la misma columna; en la última fila, sale de la tabla
        if !(e := this.EnFila(t))
            return false
        if (e.z >= t.Largo())
            t.PonSel(e.z), t.Mete("`r"), this.Llano(t), this.Cuerpo(t)
        else if this.EsFila(t.Rango(e.z + 1, e.z + 2))
            x := this.Celda(t, e.z + 1, e.c), t.PonSel(x[2])
        else
            t.PonSel(e.z + 1)
        return true
    }
    static BorraFila(t, adel) {
        q := t.Sel
        if (q[1] != q[2])
            return this.VaciaSel(t)
        if (e := this.EnFila(t, q[2])) {
            x := this.Celda(t, e.a, e.c)
            return adel ? q[2] >= x[2] : q[2] <= x[1]        ; en la punta de la celda no hay nada para borrar
        }
        if (!adel && q[2] > 0 && t.Inicio(q[2]) = q[2] && this.EsFila(t.Rango(p := t.Inicio(q[2] - 1), q[2]))) {
            x := this.Celda(t, p, 99), t.PonSel(x[2])       ; desde abajo: entra en la última celda en vez de pegar los renglones
            return t.Fin(q[2]) != q[2] || true
        }
        if (adel && q[2] < t.Largo() && t.Fin(q[2]) = q[2] && this.EsFila(t.Rango(q[2] + 1, q[2] + 2)))
            return true
        return false
    }
    ; una selección que cruza celdas borra el contenido, no la tabla. Si abarca filas enteras, las borra
    static VaciaSel(t) {
        q := t.Sel, s := t.Rango(q[1], q[2])
        a := this.EnFila(t, q[1]), b := this.EnFila(t, q[2])
        if (!a && !b || a && b && a.a = b.a && !InStr(s, "`t") && !InStr(s, this.M, true))
            return false
        if (q[1] = 0 && q[2] >= t.Largo())
            return false
        if (a && b && q[1] <= a.m && q[2] >= b.z && a.a != b.a || !(a && b)) {   ; filas completas o parte de afuera: por renglones enteros
            p := a ? a.a : q[1], z := b ? b.z : q[2]
            this.Pone(t, p, z, [{r: [], h: 0, raw: 0}]), t.PonSel(p), this.Llano(t), this.Cuadros(t, true)
            return true
        }
        ls := this.Lineas(t, a.a, b.z), p := a.a
        for o in ls {
            n := 0, r := []
            for x in o.r {
                w := StrLen(x[1]), i := p + n, n += w
                if (x[2] & 32 && SubStr(x[1], 1, 1) == this.M || x[1] == this.W || i + w <= q[1] || i >= q[2]) {
                    r.Push(x)
                    continue
                }
                if (x[2] & 32)
                    continue
                r.Push([SubStr(x[1], 1, Max(0, q[1] - i)) RegExReplace(SubStr(x[1], Max(0, q[1] - i) + 1, Min(w, q[2] - i) - Max(0, q[1] - i)), "[^\t]") SubStr(x[1], Min(w, q[2] - i) + 1), x[2]])
            }
            o.r := this.UneF(r), p += n + 1
        }
        this.Pone(t, a.a, b.z, ls), t.PonSel(Max(q[1], a.m)), this.Cuadros(t, true)
        return true
    }
    ; ── Medidas y dibujo ──
    static Parrafo(t, mas, sang, tabs, desp) {              ; formato de párrafo de la selección
        pf := Buffer(188, 0), NumPut("uint", 188, "uint", mas, pf), NumPut("int", sang, pf, 12), NumPut("short", tabs.Length, pf, 26)
        for x in tabs
            NumPut("int", x, pf, 24 + A_Index * 4)
        NumPut("int", desp, pf, 160), NumPut("int", tabs.Length || sang ? t.asp.fs * 13 : 0, pf, 164), NumPut("uchar", tabs.Length || sang ? 3 : 0, pf, 170), t.S(0x447, 0, pf.Ptr)
    }
    static Llano(t) => (t.Deshacer(false), this.Parrafo(t, 0x195, 0, [], 0), t.Deshacer(true))
    static Anchos(t, filas, total) {                        ; reparte el ancho: parejo, y más a la columna que lo necesita
        dc := DllCall("GetDC", "ptr", 0, "ptr"), sis := DllCall("GetDeviceCaps", "ptr", dc, "int", 90), nec := [], sz := Buffer(8)
        f := DllCall("CreateFontW", "int", -Round(t.asp.fs * sis / 144), "int", 0, "int", 0, "int", 0, "int", 600, "uint", 0, "uint", 0, "uint", 0, "uint", 1, "uint", 0, "uint", 0, "uint", 0, "uint", 0, "wstr", t.asp.fuente, "ptr"), v := DllCall("SelectObject", "ptr", dc, "ptr", f, "ptr")
        for l in filas
            for c in StrSplit(this.Visto(l) "`t", "`t") {     ; el `t extra evita una lista vacía
                if (A_Index > StrLen(RegExReplace(l, "[^\t]")) + 1)
                    break
                DllCall("GetTextExtentPoint32W", "ptr", dc, "wstr", c, "int", StrLen(c), "ptr", sz), w := NumGet(sz, 0, "int") * 1440 // sis + this.borde * 2 + 60
                if (nec.Length < A_Index)
                    nec.Push(w)
                else
                    nec[A_Index] := Max(nec[A_Index], w)
            }
        DllCall("SelectObject", "ptr", dc, "ptr", v), DllCall("DeleteObject", "ptr", f), DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        an := [], fijo := Map(), queda := total, n := nec.Length
        loop n {                                            ; las que no entran en su parte toman lo suyo; el resto se reparte
            cam := false, par := queda / Max(1, n - fijo.Count)
            for w in nec
                if (!fijo.Has(A_Index) && w > par)
                    fijo[A_Index] := w, queda -= w, cam := true
            if !cam
                break
        }
        par := Max(400, queda / Max(1, n - fijo.Count)), x := 0
        for w in nec
            x += fijo.Has(A_Index) ? w : par, an.Push(Round(x))
        return an
    }
    ; recalcula las columnas de cada tabla y, si cambiaron, las aplica
    static Cuadros(t, forzar := false) {
        if !t.Rico
            return
        tx := t.Texto, viejo := t.cua, t.cua := []
        if !InStr(tx, this.M, true) {
            if viejo.Length
                DllCall("InvalidateRect", "ptr", t.h, "ptr", 0, "int", 1)
            return
        }
        Orto.Cuelga(t), dc := DllCall("GetDC", "ptr", 0, "ptr"), sis := DllCall("GetDeviceCaps", "ptr", dc, "int", 90), DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        tot := Max(1500, (App.zw * Gfx.esc - 6) * 1440 / sis * 100 / App.zoomT), p := 0, g := 0, ls := StrSplit(tx, "`r"), pon := []
        for l in ls {
            if this.EsFila(l) {
                if !g
                    g := {i: [], l: [], prev: A_Index = 1 ? 2 : ls[A_Index - 1] = "" ? 1 : 0}
                g.i.Push(p), g.l.Push(l), g.z := p + StrLen(l)
            }
            p += StrLen(l) + 1
            if (g && (A_Index = ls.Length || !this.EsFila(ls[A_Index + 1]))) {
                g.an := this.Anchos(t, g.l, tot), g.k := g.l.Length
                for x in g.an
                    g.k .= "," x
                g.sig := A_Index < ls.Length, t.cua.Push(g), k := t.cua.Length
                if (forzar || viejo.Length < k || viejo[k].k != g.k)
                    pon.Push(g)
                g := 0
            }
        }
        if (pon.Length)
            Md.Quieto(t, () => this.PonCuadros(t, pon))
        else
            DllCall("InvalidateRect", "ptr", t.h, "ptr", 0, "int", 1)
    }
    static PonCuadros(t, pon) {
        for g in pon {
            tb := []
            for x in g.an
                if (A_Index < g.an.Length)
                    tb.Push(x + this.borde)
            t.PonSel(g.i[1], g.z, false), this.Parrafo(t, 0x195, this.borde, tb, this.aire)
            for l in g.l                                    ; fila vacía: el fin de renglón toma la altura de la letra
                if (Trim(this.Visto(l), "`t") = "")
                    z := g.i[A_Index] + StrLen(l), t.PonSel(z, z + 1, false), this.Pon(t, 0xE0000100, 0, t.asp.fs * 10, t.asp.tx, t.asp.fuente)
            if g.sig
                t.PonSel(g.z + 1, g.z + 1, false), this.Parrafo(t, 0x195, 0, [], 0)
        }
    }
    static Lados(t, g) {                                    ; posiciones en pantalla de los bordes de una tabla
        static b := Buffer(8)
        t.S(0xD6, b.Ptr, g.i[1]), dc := DllCall("GetDC", "ptr", 0, "ptr"), sis := DllCall("GetDeviceCaps", "ptr", dc, "int", 90), DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        k := sis / 1440 * App.zoomT / 100, x0 := NumGet(b, 0, "int") - Round(this.borde * k), xs := [Max(0, x0)], ys := [], m := Round(this.aire * k / 2)
        for x in g.an
            xs.Push(x0 + Round(x * k))
        for i in g.i
            y := t.Y(i), ys.Push(A_Index = 1 && !g.prev ? y - 1 : A_Index = 1 && g.prev = 2 ? Max(y - m, y > -m ? 0 : y - m) : y - m)
        ys.Push(g.sig ? t.Y(g.z + 1) - m : t.Y(g.z) + App.AltoMin() + m)
        return {x: xs, y: ys}
    }
    static Dibuja(t) {
        dc := DllCall("GetDC", "ptr", t.h, "ptr"), la := DllCall("CreatePen", "int", 0, "int", 1, "uint", Tema.P.oscuro ? 0x9C9C9C : 0x8C8C8C, "ptr"), v := DllCall("SelectObject", "ptr", dc, "ptr", la, "ptr"), al := App.zh * Gfx.esc, lar := t.Largo()
        L := (x, y, x2, y2) => (DllCall("MoveToEx", "ptr", dc, "int", x, "int", y, "ptr", 0), DllCall("LineTo", "ptr", dc, "int", x2, "int", y2))
        for g in t.cua {
            if (g.z > lar)
                continue
            q := this.Lados(t, g), y1 := q.y[1], y2 := q.y[-1]
            if (y2 < 0 || y1 > al)
                continue
            for y in q.y
                (y >= -2 && y <= al) ? L(q.x[1], y, q.x[-1] + 1, y) : 0
            for x in q.x
                L(x, Max(-2, y1), x, Min(al + 2, y2))
        }
        DllCall("SelectObject", "ptr", dc, "ptr", v), DllCall("DeleteObject", "ptr", la), DllCall("ReleaseDC", "ptr", t.h, "ptr", dc)
    }
    static Clic(t, x, y) {                                  ; clic en la parte vacía de una celda: el cursor va a esa celda
        for g in t.cua {
            q := this.Lados(t, g)
            if (y < q.y[1] || y >= q.y[-1] || x < q.x[1] || x > q.x[-1])
                continue
            f := 1, c := 1
            loop g.i.Length
                if (y >= q.y[A_Index])
                    f := A_Index
            loop q.x.Length - 1
                if (x >= q.x[A_Index])
                    c := A_Index
            e := this.Celda(t, g.i[f], c), b := Buffer(8), t.S(0xD6, b.Ptr, e[2]), xf := NumGet(b, 0, "int"), yf := NumGet(b, 4, "int"), t.S(0xD6, b.Ptr, e[1]), xi := NumGet(b, 0, "int")
            if (e[1] = e[2] || y >= yf && x >= xf)
                return (t.PonSel(e[2]), e[1] = e[2] ? this.Cuerpo(t) : 0, true)
            if (x <= xi && y < yf + App.AltoMin())
                return (t.PonSel(e[1]), true)
            return false
        }
        return false
    }
}
; ══════════════════════════ ACTUALIZACIONES ═══════════════════════════
; Cada tanto (se elige en Ajustes) mira en GitHub cuál es el último release del programa. Solo avisa: instalar lo decide cada uno.
class Actualiza {
    static web := "https://esqueletonbxapp.netlify.app/", api := "https://api.github.com/repos/", gh := "https://github.com/", via := 1, clave := "", cada := "abrir", est := "", nueva := "", nov := "", arch := "", falla := "", cuando := "", h := 0, t0 := 0, manual := false
    static cadas := ["abrir", "hora", "dia", "semana", "nunca"], cadaT := ["Cada vez que lo abro", "Cada hora", "Una vez por día", "Una vez por semana", "Nunca"]
    static Repo => "EsqueletonBX/" RegExReplace(this.clave, "Modern[oa]$", "-$0")       ; Calculadora-Moderna, Bloc-Moderno, Grabadora-Moderna
    static Cfg => App.dir "\config.ini"
    static Temp => A_Temp "\" this.clave "-Instalador.exe"
    static Ini(clave, buscar := true) {
        this.clave := clave, this.cada := IniRead(this.Cfg, "actualizaciones", "cada", IniRead(this.Cfg, "actualizaciones", "sola", 1) = 0 ? "nunca" : "abrir"), this.cuando := IniRead(this.Cfg, "actualizaciones", "cuando", "")
        this.fMira := ObjBindMethod(this, "Mira"), v := IniRead(this.Cfg, "actualizaciones", "version", "")
        try FileDelete(this.Temp)                           ; el instalador de la actualización anterior
        if (v != App.version)
            this.Anota("version", App.version), v != "" && VerCompare(App.version, v) > 0 ? App.Aviso("Listo: se actualizó a la versión " App.version) : 0
        if !this.Cual
            this.cada := "abrir"
        if buscar
            SetTimer(ObjBindMethod(this, "Turno", true), -1200), SetTimer(ObjBindMethod(this, "Turno"), 3600000)
    }
    static Anota(k, v) {
        try DirCreate(App.dir), IniWrite(v, this.Cfg, "actualizaciones", k)
    }
    static Cual {                                           ; lugar de la opción elegida en la lista
        get {
            for k in this.cadas
                if (k = this.cada)
                    return A_Index
            return 0
        }
    }
    static Turno(abre := false) {                           ; ¿ya toca buscar?
        m := 99999
        if (this.cuando != "")                              ; vacía, AutoHotkey la toma como «ahora»
            try m := DateDiff(A_Now, this.cuando, "Minutes")
        if (abre && (p := IniRead(this.Cfg, "actualizaciones", "pendiente", "")) != "" && VerCompare(p, App.version) > 0)
            m := 99999                                      ; ya se había encontrado una y quedó sin instalar
        cada := Map("abrir", abre ? 0 : 1200, "hora", 55, "dia", 1200, "semana", 9900)
        if (this.cada != "nunca" && (m >= cada[this.cada] || m < 0) && !this.h)
            this.Busca()
    }
    static AlVolver() {                                     ; ya estaba abierto y se trajo adelante: cuenta como abrirlo
        if (this.cada = "abrir" && this.clave != "" && !this.h && (!this.t0 || A_TickCount - this.t0 >= 600000))
            this.Busca()                                    ; como mucho cada 10 minutos, para que GitHub no lo corte
    }
    static PonCada(i) => (this.cada := this.cadas[i], this.Anota("cada", this.cada), App.Refresca(), this.Turno())
    static DetCada => this.cada = "nunca" ? "Está apagado: podés buscarlas con el botón de arriba" : "Sin enviar datos tuyos. Solo avisa: vos elegís cuándo instalar"
    static Pide(via) {                                      ; 1: datos del release · 2: la página del último release, por si GitHub limita lo primero
        this.via := via
        try {
            this.h := ComObject("WinHttp.WinHttpRequest.5.1"), this.h.SetTimeouts(15000, 15000, 15000, 60000)
            this.h.Open("GET", via = 1 ? this.api this.Repo "/releases/latest" : this.gh this.Repo "/releases/latest", true)
            this.h.SetRequestHeader("User-Agent", this.clave "/" App.version), this.h.SetRequestHeader("Cache-Control", "no-cache")
            if (via = 1)
                this.h.SetRequestHeader("Accept", "application/vnd.github+json")
            this.h.Send(), this.t0 := A_TickCount, SetTimer(this.fMira, 200)
        } catch
            this.Mal("No se pudo conectar. Revisá internet")
        App.Refresca()
    }
    static Busca(manual := false, *) {
        if this.h
            return
        this.manual := manual, this.est := "busca", this.falla := "", this.Pide(1)
    }
    static Mal(t) {
        SetTimer(this.fMira, 0), this.h := 0, this.falla := t, this.est := this.nueva != "" ? "hay" : this.manual ? "falla" : "", App.Refresca()
        if (t != "" && this.manual && App.vista != "ajus")
            App.Aviso(t)
    }
    static Mira() {                                         ; espera sin trabar la ventana
        s := 0, t := ""
        try {
            this.h.WaitForResponse(0)
            try s := this.h.Status
        } catch
            return this.Mal("No se pudo conectar. Revisá internet")
        if (s = 200)
            try b := this.h.ResponseBody, t := Trim(StrGet(NumGet(ComObjValue(b), 8 + A_PtrSize, "ptr"), b.MaxIndex() + 1, "UTF-8"), " `t`r`n")
        if (!s || this.via = 1 && s = 200 && !(SubStr(t, -1) = "}" && InStr(t, '"body"'))) {      ; todavía no llegó, o llegó una parte
            if (A_TickCount - this.t0 > 25000)
                this.Mal(s ? "GitHub no trajo los datos esperados" : "Tardó demasiado. Probá de nuevo más tarde")
            return
        }
        SetTimer(this.fMira, 0), dir := ""
        try dir := this.h.Option[1]                         ; la dirección a la que llevó «latest» termina en el número de versión
        this.h := 0
        if (this.via = 1 && s = 200)
            return this.Lee(t)
        if (this.via = 1 && s != 404)
            return this.Pide(2)
        if (s = 200 && (RegExMatch(dir, "/releases/tag/([^/?#]*?(\d+(?:\.\d+)+))$", &v) || RegExMatch(t, "/\Q" this.Repo "\E/releases/tag/([^/?#`"&<> ]*?(\d+(?:\.\d+)+))[`"&]", &v)))
            return this.Compara(v[2], "", this.gh this.Repo "/releases/download/" v[1] "/" this.clave "-Instalador.exe")
        this.Mal(s = 404 || s = 200 ? "Todavía no hay versiones publicadas" : "GitHub no respondió bien (" s "). Probá más tarde")
    }
    static Lee(t) {
        if !RegExMatch(t, '"tag_name"\s*:\s*"[^"]*?(\d+(?:\.\d+)+)"', &v)
            return this.Mal("GitHub no trajo los datos esperados")
        u := RegExMatch(t, '"browser_download_url"\s*:\s*"([^"\\]+/' this.clave '-Instalador\.exe)"', &a) && InStr(a[1], this.gh this.Repo "/") = 1 ? a[1] : ""
        this.Compara(v[1], RegExMatch(t, '"body"\s*:\s*"((?:[^"\\]++|\\.)*+)"', &n) ? this.Renglon(n[1]) : "", u)
    }
    static Renglon(s) {                                     ; el primer renglón del texto del release, sin las marcas de formato
        for q in StrSplit(StrReplace(StrReplace(s, "\\", Chr(1)), "\r", "\n"), "\n") {
            while RegExMatch(q, "\\u([0-9a-fA-F]{4})", &u)
                q := StrReplace(q, u[0], Chr(Integer("0x" u[1])))
            q := StrReplace(StrReplace(StrReplace(q, '\"', '"'), "\/", "/"), Chr(1), "\")
            q := Trim(RegExReplace(RegExReplace(Trim(q), "^(?:#+|[-*•])\s+"), "\*\*|``"))
            if (q != "")
                return StrLen(q) > 100 ? RTrim(SubStr(q, 1, 99)) "…" : q
        }
        return ""
    }
    static Compara(v, nov, u) {
        this.cuando := A_Now, this.Anota("cuando", A_Now)
        if (u = "" || VerCompare(v, App.version) <= 0) {    ; sin instalador adjunto, todavía no está lista
            this.nueva := "", this.est := "dia", App.Refresca()
            return
        }
        this.Anota("pendiente", v), otra := this.nueva != v, this.nueva := v, this.nov := nov, this.arch := u, this.est := "hay", App.Refresca()
        if (!this.manual && otra)
            App.Aviso("Hay una versión nueva, la " v ". Tocá el botón de arriba para actualizar")
    }
    static Puesta => A_IsCompiled && InStr(A_ScriptFullPath, EnvGet("LOCALAPPDATA") "\Programs\") = 1
    static Instala(*) {
        if !this.Puesta {                                   ; se usa sin instalar: la baja de la página
            try Run(this.web)
            return
        }
        if (this.h || !App.PuedeCerrar())
            return
        this.manual := true, this.falla := "", this.est := "baja", this.h := 1, App.Refresca()
        SetTimer(() => this.Baja(), -50)                    ; primero que se vea «Descargando…»
    }
    static Baja() {
        try FileDelete(this.Temp)
        try Download("*0 " this.arch, this.Temp)      ; la ventana sigue respondiendo mientras baja
        catch
            return this.Mal("No se pudo descargar. Revisá internet")
        this.h := 0
        if !this.Sana(this.Temp) {
            try FileDelete(this.Temp)
            return this.Mal("La descarga llegó incompleta. Probá de nuevo más tarde")
        }
        if !App.PuedeCerrar()                               ; empezó a usarlo mientras bajaba
            return this.Mal("")
        try Run('"' this.Temp '" /silencioso /abrir')
        catch
            return this.Mal("Windows no dejó abrir el instalador")
        App.CierraYa()
    }
    static Sana(f) {                                        ; ¿es el instalador de esa versión, y está entero?
        try {
            b := FileRead(f, "RAW"), p := NumGet(b, 60, "uint"), n := NumGet(b, p + 6, "ushort"), s := p + 24 + NumGet(b, p + 20, "ushort"), fin := 0
            if (NumGet(b, 0, "ushort") != 0x5A4D || NumGet(b, p, "uint") != 0x4550)
                return false
            loop n
                fin := Max(fin, NumGet(b, s + (A_Index - 1) * 40 + 16, "uint") + NumGet(b, s + (A_Index - 1) * 40 + 20, "uint"))
            return b.Size >= fin && VerCompare(FileGetVersion(f), this.nueva ".0") = 0
        }
        return false
    }
    ; ── En la página de Ajustes ────────────────────────────────────────
    static Titulo => this.est = "hay" || this.est = "baja" ? "Versión " this.nueva " disponible" : this.est = "dia" ? "Tenés la última versión" : "Versión " App.version
    static Detalle {
        get {
            if (this.falla != "")
                return this.falla
            if (this.est = "hay")
                return this.nov != "" ? this.nov : "Tarda unos segundos y se vuelve a abrir sola"
            if (this.est = "baja")
                return "Cuando termine, se cierra y se vuelve a abrir ya actualizado"
            return this.cuando = "" ? "Todavía no se buscaron actualizaciones" : "Última búsqueda: " FormatTime(this.cuando, "dd/MM/yyyy HH:mm")
        }
    }
    ; botón arriba de la ventana, mientras haya una versión nueva. xd: borde derecho. Devuelve lo que ocupa
    static Arriba(xd, y, corto := false) {
        if (this.nueva = "" || App.vista = "ajus")
            return 0
        P := Tema.P, id := "act.p", oc := this.est = "baja", t := oc ? "Descargando…" : corto ? "Actualizar" : "Actualizar a la " this.nueva
        w := Ceil(Gfx.Mide(t, 13, "s")) + 24, x := xd - w
        App.Fondo(id, x, y, w, 26, 6, oc ? P.num : P.acento), Gfx.Texto(t, x, y - 1, w, 26, 13, oc ? P.texto3 : P.enAcento, 1, "s", true)
        App.Hit(id, x, y, w, 26, oc ? 0 : () => SetTimer(() => this.Instala(), -1))
        return w + 10
    }
    static Boton(x, y, w) {
        P := Tema.P, id := "act.b", hay := this.est = "hay", oc := this.h != 0
        t := this.est = "busca" ? "Buscando…" : this.est = "baja" ? "Descargando…" : hay ? "Actualizar ahora" : "Buscar actualizaciones"
        App.Fondo(id, x, y, w, 36, 6, hay ? P.acento : P.num), Gfx.Borde(x, y, w, 36, 6, P.borde), Gfx.Texto(t, x, y - 1, w, 36, 13.5, hay ? P.enAcento : oc ? P.texto3 : P.texto, 1, hay ? "s" : "n", true)
        App.Hit(id, x, y, w, 36, oc ? 0 : hay ? () => SetTimer(() => this.Instala(), -1) : () => this.Busca(true))
    }
}
; ══════════════════════════ DESPLAZAMIENTO SUAVE ══════════════════════
class Rueda {
    static meta := Map(), pos := Map(), puesto := Map(), anda := false, fn := 0, propio := false
    static tira := 0, fPre := 0                             ; tira: toda la página de Ajustes ya dibujada, a lo largo
    static Gira(k, d) {                                     ; k: lista o página · d: cuánto se mueve
        mx := App.lim[k].max, a := App.scr.Get(k, 0)
        if !App.animV {
            App.scr[k] := Max(0, Min(mx, a + d))
            if !this.Muestra(k)
                App.Refresca()
            return
        }
        if !this.meta.Has(k)
            App.scr[k] := a := Round(a * Gfx.esc) / Gfx.esc, this.meta[k] := a, this.pos[k] := a, this.puesto[k] := a
        this.meta[k] := Max(0, Min(mx, this.meta[k] + d))
        if this.anda
            return
        if !this.fn
            this.fn := ObjBindMethod(this, "Corre")
        this.anda := true, SetTimer(this.fn, -1)
    }
    static Ms() {
        static f := (DllCall("QueryPerformanceFrequency", "int64*", &q := 0), q)
        DllCall("QueryPerformanceCounter", "int64*", &t := 0)
        return t / f * 1000
    }
    static Corre() {                                        ; un paso por cada cuadro de la pantalla, hasta llegar
        Critical("Off")
        t := this.Ms() - 12, listo := true
        try while this.meta.Count {
            ah := this.Ms()
            if (App.sucio = "" || ah - t > 200)
                listo := this.Paso(Min(50, ah - t)), t := ah
            if listo
                try DllCall("dwmapi\DwmFlush")
            if (this.Ms() - ah < 4)                         ; sin composición de Windows no espera: se espera acá
                DllCall("Sleep", "uint", 7)
            Sleep(-1)                                       ; atiende la rueda, el mouse y el dibujo
        }
        this.meta.Clear(), this.anda := false, this.propio := true, App.Refresca(), this.propio := false
        if !this.fLibera
            this.fLibera := ObjBindMethod(this, "Libera")
        SetTimer(this.fLibera, -5000)                       ; cinco segundos sin deslizar: se tira la tira
    }
    static Paso(dt) {                                       ; devuelve si ya quedó en pantalla
        Critical
        cual := ""
        for k in this.meta.Clone() {
            if (!App.lim.Has(k) || App.scr.Get(k, 0) != this.puesto[k]) {      ; cambió de página, o se movió la barra con el mouse
                this.meta.Delete(k)
                continue
            }
            f := this.meta[k] - this.pos[k], mn := 1 / Gfx.esc, s := Max(mn, Abs(f) * (1 - Exp(-dt / 60)))      ; nunca menos de un píxel: así no se arrastra al llegar
            this.pos[k] := Abs(f) <= s ? this.meta[k] : this.pos[k] + (f > 0 ? s : -s)
            App.scr[k] := this.puesto[k] := Round(this.pos[k] * Gfx.esc) / Gfx.esc       ; en píxeles enteros, para que el texto no tiemble
            if (this.pos[k] = this.meta[k])
                this.meta.Delete(k)
            cual := k
        }
        r := cual = "" || this.meta.Count < 2 && this.Muestra(cual)
        if !r
            this.propio := true, App.Refresca(), this.propio := false
        Critical("Off")
        return r
    }
    ; ── Ajustes: la página se dibuja entera una vez, y al moverla solo se copia el pedazo que se ve ──
    static Vence() {                                        ; algo cambió: la próxima vez se vuelve a dibujar
        if this.propio
            return
        if (this.tira && App.vista != "ajus")
            this.Suelta(), SetTimer(ObjBindMethod(Gfx, "Recorta"), -1000)
        if this.tira
            this.tira.ok := false
        if (App.vista = "ajus" && this.tira) {              ; solo si se está usando: entrar a Ajustes no la arma
            if !this.fPre
                this.fPre := ObjBindMethod(this, "Antes")
            SetTimer(this.fPre, -150)
        }
    }
    ; la tira ocupa varios MB: si no se desliza por un rato, se tira y se devuelve la memoria
    static fLibera := 0
    static Libera() {
        if (this.anda || App.arrastre || !this.tira)
            return
        this.Suelta(), Gfx.Recorta()
    }
    static Antes() {                                        ; la prepara apenas hay un momento libre
        if (App.vista != "ajus" || App.arrastre)
            return
        if (App.sucio != "" || App.pintando)
            SetTimer(this.fPre, -150)
        else if this.Puede("ajus")
            this.Prepara()
    }
    static Puede(k) => k = "ajus" && App.vista = "ajus" && !App.pintando && !App.pop && !(App.HasOwnProp("dlg") && App.dlg) && App.avisoT = ""
        && Tema.material != "HyperGlass" && Gfx.g && App.escUsada = Gfx.esc && App.lim.Has(k) && App.lim[k].max > 0
    static Suelta() {
        if (t := this.tira)
            this.tira := 0, DllCall("gdiplus\GdipDeleteGraphics", "ptr", t.g), DllCall("gdiplus\GdipDisposeImage", "ptr", t.bmp), DllCall("SelectObject", "ptr", t.hdc, "ptr", t.viejo), DllCall("DeleteObject", "ptr", t.hbm), DllCall("DeleteDC", "ptr", t.hdc)
    }
    static Prepara() {
        Critical
        L := App.lim["ajus"], e := Gfx.esc, w := Gfx.w, alto := Gfx.h + Ceil(L.max * e) + 1
        if ((t := this.tira) && t.ok && t.w = w && t.esc = e && t.y = L.y && t.max = L.max && t.x = L.x)
            return true
        if (w * alto > 30000000 || App.pintando)
            return false
        P := ["g", "hdc", "hbm", "viejo", "bmp", "w", "h"], g0 := {}, t := this.tira
        for n in P
            g0.%n% := Gfx.%n%
        if (t && (t.w != w || t.h != alto || t.esc != e))
            this.Suelta(), t := 0
        l0 := App.lim, s0 := App.scr["ajus"], so := App.sobre, an := App.anim, sg := App.sigue, h0 := App.hitsN, c0 := App.clips, z0 := App.HasOwnProp("zona") ? App.zona : 0, l1 := App.lim.Clone(), ap := App.HasOwnProp("pildora") ? [App.altoPrev, App.pildora] : 0
        l1["ajus"] := {x: L.x, y: L.y, w: L.w, h: L.h, max: 0}
        App.pintando := true                                ; un dibujo que llegue mientras tanto espera su turno
        try {
            if t {
                for n in P
                    Gfx.%n% := t.%n%
            } else
                Gfx.g := 0, Gfx.Lienzo(w, alto)
            App.lim := l1, App.scr["ajus"] := 0, App.sobre := "", App.anim := Map()
            App.Pinta(w / e, alto / e, [L.x, L.y, L.w, alto / e - L.y])
            DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1), DllCall("GdiFlush")
            t := {ok: true, esc: e, x: L.x, y: L.y, max: L.max}
            for n in P
                t.%n% := Gfx.%n%
            this.tira := t
        } finally {
            for n in P
                Gfx.%n% := g0.%n%
            App.lim := l0, App.scr["ajus"] := s0, App.sobre := so, App.anim := an, App.sigue := sg, App.hitsN := h0, App.clips := c0, App.zona := z0, App.pintando := false
            if ap
                App.altoPrev := ap[1], App.pildora := ap[2]
            if App.repinta                                  ; llegó un pedido de dibujo mientras tanto
                App.repinta := false, this.propio := true, App.Refresca(), this.propio := false
        }
        return true
    }
    static Muestra(k) {                                     ; copia a la ventana el pedazo que corresponde
        if (!this.Puede(k) || App.sucio != "" || !this.Prepara())
            return false
        Critical
        t := this.tira, L := App.lim[k], e := Gfx.esc, sc := Round(App.scr[k] * e)
        x := Ceil((L.x + 12) * e), y := Round(L.y * e), w := Round((L.x + L.w) * e) - x, h := Round((L.y + L.h) * e) - y
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1)
        DllCall("BitBlt", "ptr", Gfx.hdc, "int", x, "int", y, "int", w, "int", h, "ptr", t.hdc, "int", x, "int", y + sc, "uint", 0xCC0020)
        DllCall("GdiFlush")
        al := Max(24, L.h * L.h / (L.h + L.max)), an := App.presion = "barra." k || App.sobre = "barra." k ? 6 : 3
        Gfx.Caja(L.x + L.w - 4 - an, L.y + 3 + (L.h - 6 - al) * App.scr[k] / L.max, an, al, an / 2, Tema.P.texto3)
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1), DllCall("GdiFlush")
        this.Botones(L, App.scr[k])
        dc := DllCall("GetDC", "ptr", App.hwnd, "ptr"), de := Tema.falso ? Papel.Junta(x, y, w, h) : Gfx.hdc
        DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", w, "int", h, "ptr", de, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", App.hwnd, "ptr", dc)
        if !this.fLibera                                    ; también al arrastrar la barra: si después no se usa, se tira
            this.fLibera := ObjBindMethod(this, "Libera")
        SetTimer(this.fLibera, -5000)
        return true
    }
    static Botones(L, s) {                                  ; los botones se corren junto con el dibujo
        d := s - (L.HasOwnProp("va") ? L.va : L.s0), L.va := s
        if !d
            return
        q := []
        for z in App.hits {
            if (z.x >= L.x + 18 && z.x + z.w <= L.x + L.w - 14 && z.y >= L.y && z.y < L.y + L.h) {
                b := Min(L.y + L.h, z.y + z.h - d), z.y := Max(L.y, z.y - d), z.h := b - z.y
                if (z.h <= 0) {
                    App.rects.Delete(z.id)
                    continue
                }
                App.rects[z.id] := [z.x, z.y, z.w, z.h]
            }
            q.Push(z)
        }
        App.hits := q
    }
}
; ══════════════════════════ IDIOMA DE LA INTERFAZ ════════════════════════
; Los textos se escriben en español en todo el programa y se traducen al dibujarlos.
; Lo que escribe la persona (documentos, nombres de archivo, búsquedas) nunca pasa por acá.
class Lengua {
    static lang := "es", en := Map(), pat := [], falta := 0
    static nombres := ["Español", "English"], codigos := ["es", "en"]
    static Sistema() {                                      ; español si Windows está en español; si no, inglés
        id := 0
        try id := DllCall("GetUserDefaultUILanguage", "ushort")
        return (id & 0x3FF) = 0x0A ? "es" : "en"
    }
    static Pon(c) {
        this.lang := c = "en" ? "en" : "es", this.ya.Clear()
        if (this.lang = "en" && !this.en.Count)            ; la lista se carga recién cuando hace falta
            LenguaEn.Carga()
    }
    static ya := Map()                                      ; lo que ya se tradujo con un patrón, o que no tiene traducción
    static Tr(s) {
        if (this.lang = "es" || !(s is String) || s = "")
            return s
        if this.en.Has(s)
            return this.en[s]
        if this.ya.Has(s)
            return this.ya[s]
        r := s
        if RegExMatch(s, "[A-Za-zÁÉÍÓÚáéíóúñÑ]")             ; los números solos no se traducen
            for p in this.pat                               ; textos armados con datos: «Lín 3, Col 5», «¿Reemplazar «nota.txt»?»
                if RegExMatch(s, p[1], &m) {
                    r := p[2] is String ? RegExReplace(s, p[1], p[2]) : p[2](m)
                    break
                }
        if (r == s && this.falta && RegExMatch(s, "[a-zA-ZáéíóúñÁÉÍÓÚÑ]{3}"))   ; solo para las pruebas: anota lo que falta traducir
            this.falta[s] := 1
        if (this.ya.Count > 3000)
            this.ya.Clear()
        return this.ya[s] := r
    }
    static Lineas(s) {                                      ; un texto de varios renglones: cada uno por separado
        if (this.lang = "es" || !InStr(s, "`n"))
            return this.Tr(s)
        r := ""
        loop parse s, "`n"
            r .= (A_Index = 1 ? "" : "`n") this.Tr(A_LoopField)
        return r
    }
}
Tr(s) => Lengua.Tr(s)

; ══════════════════════════ TRADUCCIONES AL INGLÉS ════════════════════════
; Se genera con act/hace_en.py a partir de act/en_comun.py y en.py: no editar a mano.
class LenguaEn {
    static Carga() {
        m := Lengua.en, p := Lengua.pat
        m["Sistema"] := "System"
        m["Oscuro"] := "Dark"
        m["Claro"] := "Light"
        m["Acrílico"] := "Acrylic"
        m["Sólido"] := "Solid"
        m["Predeterminado"] := "Default"
        m["Grafito"] := "Graphite"
        m["Más transparente"] := "More transparent"
        m["Más opaco"] := "More opaque"
        m["Nítido"] := "Sharp"
        m["Suave"] := "Smooth"
        m["Automático"] := "Automatic"
        m["Fondo de pantalla"] := "Wallpaper"
        m["Celeste"] := "Sky blue"
        m["Menta"] := "Mint"
        m["Violeta"] := "Violet"
        m["Rosa"] := "Pink"
        m["Naranja"] := "Orange"
        m["Rojo"] := "Red"
        m["Amarillo"] := "Yellow"
        m["Sistema (el de Windows)"] := "System (the Windows one)"
        m["Ajustes"] := "Settings"
        m["Actualizaciones"] := "Updates"
        m["Apariencia"] := "Appearance"
        m["Idioma"] := "Language"
        m["Idioma de los menús y botones"] := "Language of menus and buttons"
        m["Buscar actualizaciones automáticamente"] := "Check for updates automatically"
        m["Material de la ventana"] := "Window material"
        m["Origen del efecto"] := "Effect source"
        m["Todos los materiales, menos Sólido, muestran tu fondo desenfocado"] := "All materials except Solid show your blurred wallpaper"
        m["Automático elige lo mejor para cada material"] := "Automatic chooses the best for each material"
        m["Tono liso, sin transparencia"] := "Plain color, no transparency"
        m["Tono liso: tu Windows no está mostrando la transparencia"] := "Plain color: your Windows is not showing transparency"
        m["Dibujado por el programa con tu fondo de pantalla"] := "Drawn by the app using your wallpaper"
        m["Dibujado por Windows"] := "Drawn by Windows"
        m["Color de fondo"] := "Background color"
        m["El de cada material, o el gris azulado del tema graphite de rustyfiles"] := "Each material's own, or the bluish gray of rustyfiles' graphite theme"
        m["Se nota en el tema oscuro y con el fondo liso"] := "Noticeable in the dark theme with a plain background"
        m["Transparencia"] := "Transparency"
        m["Con este material no cambia nada: el fondo es liso"] := "With this material it changes nothing: the background is plain"
        m["Cuánto se ve lo que hay detrás"] := "How much of what is behind shows through"
        m["Tema"] := "Theme"
        m["Oscuro, claro o el que use Windows"] := "Dark, light or whatever Windows uses"
        m["Color de acento"] := "Accent color"
        m["Tamaño de la interfaz"] := "Interface size"
        m["Agranda o achica menús y botones"] := "Makes menus and buttons bigger or smaller"
        m["Letra de los menús"] := "Menu font"
        m["Nítido usa el ClearType de Windows cuando el fondo es liso"] := "Sharp uses Windows ClearType when the background is plain"
        m["Animaciones"] := "Animations"
        m["Al minimizar, maximizar y pasar el mouse"] := "When minimizing, maximizing and hovering"
        m["Hecho por EsqueletonBX con AutoHotkey 2.0.35. No necesitás instalar AutoHotkey para usarlo."] := "Made by EsqueletonBX with AutoHotkey 2.0.35. You don't need to install AutoHotkey to use it."
        m["Abrir Configuración"] := "Open Settings"
        m["No se pudo abrir Configuración"] := "Couldn't open Settings"
        m["Te lleva a Configuración. Windows pide que lo elijas vos"] := "Takes you to Windows Settings. Windows asks you to choose it yourself"
        m["Siempre visible"] := "Always on top"
        m["Siempre visible: activado"] := "Always on top: on"
        m["Siempre visible: desactivado"] := "Always on top: off"
        m["Aceptar"] := "OK"
        m["Cancelar"] := "Cancel"
        m["Cerrar"] := "Close"
        m["Guardar"] := "Save"
        m["Minimizar"] := "Minimize"
        m["Maximizar"] := "Maximize"
        m["Restaurar"] := "Restore"
        m["Primero respondé la pregunta que está abierta"] := "First answer the open question"
        m["Cada vez que lo abro"] := "Every time I open it"
        m["Cada hora"] := "Every hour"
        m["Una vez por día"] := "Once a day"
        m["Una vez por semana"] := "Once a week"
        m["Nunca"] := "Never"
        m["Está apagado: podés buscarlas con el botón de arriba"] := "It's off: you can check with the button above"
        m["Sin enviar datos tuyos. Solo avisa: vos elegís cuándo instalar"] := "Sends none of your data. It only lets you know: you choose when to install"
        m["No se pudo conectar. Revisá internet"] := "Couldn't connect. Check your internet"
        m["GitHub no trajo los datos esperados"] := "GitHub didn't return the expected data"
        m["Tardó demasiado. Probá de nuevo más tarde"] := "It took too long. Try again later"
        m["Todavía no hay versiones publicadas"] := "No versions published yet"
        m["No se pudo descargar. Revisá internet"] := "Couldn't download. Check your internet"
        m["La descarga llegó incompleta. Probá de nuevo más tarde"] := "The download was incomplete. Try again later"
        m["Windows no dejó abrir el instalador"] := "Windows didn't allow opening the installer"
        m["Tenés la última versión"] := "You have the latest version"
        m["Tarda unos segundos y se vuelve a abrir sola"] := "It takes a few seconds and reopens by itself"
        m["Cuando termine, se cierra y se vuelve a abrir ya actualizado"] := "When it's done, it closes and reopens already updated"
        m["Todavía no se buscaron actualizaciones"] := "Updates haven't been checked yet"
        m["Descargando…"] := "Downloading…"
        m["Actualizar"] := "Update"
        m["Buscando…"] := "Checking…"
        m["Actualizar ahora"] := "Update now"
        m["Buscar actualizaciones"] := "Check for updates"
        m["Vidrio en vivo: se ve lo que hay detrás de la ventana"] := "Live glass: shows what is behind the window"
        m["Ver lo que hay detrás"] := "Show what is behind"
        m["Tu Windows no lo permite: se ve el fondo de pantalla"] := "Your Windows doesn't allow it: the wallpaper is shown"
        m["En vivo: íconos y ventanas de atrás"] := "Live: icons and windows behind"
        m["Solo el fondo de pantalla. La ventana sale en las capturas"] := "Only the wallpaper. The window appears in screenshots"
        m["Escarcha"] := "Frost"
        m["Cuánto se desenfoca lo que hay detrás"] := "How much what is behind is blurred"
        m["Tinte"] := "Tint"
        m["Oscurece o aclara el vidrio para que se lea bien"] := "Darkens or lightens the glass so text is easy to read"
        m["Refracción de bordes"] := "Edge refraction"
        m["Los bordes curvan lo de atrás, como un vidrio grueso"] := "The edges bend what is behind, like thick glass"
        m["Saturación de color"] := "Color saturation"
        m["Colores más apagados o más vivos"] := "Duller or more vivid colors"
        m["Capa de superficie"] := "Surface layer"
        m["Un velo claro y parejo por encima del vidrio"] := "An even, light veil over the glass"
        m["Sin refracción si está maximizada"] := "No refraction when maximized"
        m["Desactiva la refracción de bordes en las ventanas maximizadas"] := "Turns off edge refraction on maximized windows"
        m["Congelar el vidrio cuando no esté al frente"] := "Freeze the glass when not in front"
        m["Se actualiza solo mientras la ventana está adelante. Gasta menos"] := "Updates only while the window is in front. Uses less power"
        m["Configuración de HyperGlass"] := "HyperGlass settings"
        m["Los cambios se ven al instante"] := "Changes show instantly"
        m["Restablecer valores"] := "Reset to defaults"
        m["Cuánto se desenfoca. En 0 es transparente"] := "How much it blurs. At 0 it is clear"
        m["Cuánto tono del tema va encima del vidrio"] := "How much theme tone goes over the glass"
        m["Cuánto desvían los bordes lo de atrás"] := "How much the edges bend what is behind"
        m["Qué tan intensos se ven los colores"] := "How intense the colors look"
        m["Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"] := "How much the surfaces cover the glass. Too low is hard to read"
        m["Guarda la última imagen y gasta menos"] := "Keeps the last image and uses less power"
        m["Actualizar el vidrio al arrastrar"] := "Update the glass while dragging"
        m["Copia lo de atrás en cada movimiento. Puede quedar atrasado"] := "Copies what is behind on every move. It may lag behind"
        m["Mientras arrastrás, el fondo queda quieto y se actualiza al soltar"] := "While dragging, the background stays still and updates on release"
        m["Motor del vidrio"] := "Glass engine"
        m["Propio"] := "Own"
        m["Windows: fluido al arrastrar, con menos ajustes"] := "Windows: smooth when dragging, fewer settings"
        m["Windows no muestra transparencias: se usa el propio"] := "Windows isn't showing transparency: the app's own glass is used"
        m["Propio: todos los ajustes, quieto al arrastrar"] := "Own: all settings, still while dragging"
        m["Los efectos de transparencia de Windows están apagados: se usa el propio"] := "Windows transparency effects are off: the app's own glass is used"
        m["El origen del efecto no está en Automático: se usa el propio"] := "The effect source isn't Automatic: the app's own glass is used"
        m["Gris acrílico liso, igual que en rustyfiles"] := "Plain acrylic gray, same as rustyfiles"
        m["Sin título"] := "Untitled"
        m["Nota"] := "Note"
        m["UTF-8 con BOM"] := "UTF-8 with BOM"
        m["Mac clásico (CR)"] := "Classic Mac (CR)"
        m["Texto"] := "Text"
        m["El archivo pesa más de 100 MB. Es demasiado grande para abrirlo acá."] := "The file is over 100 MB. It is too big to open here."
        m["No se pudo escribir el archivo completo. ¿Queda espacio en el disco?"] := "Couldn't write the whole file. Is there space left on the disk?"
        m["Seleccioná texto de una sola línea"] := "Select text on a single line"
        m["Insertar un enlace"] := "Insert a link"
        m["Pegá la dirección:"] := "Paste the address:"
        m["Insertar"] := "Insert"
        m["Poné el cursor adentro de una tabla"] := "Put the cursor inside a table"
        m["La primera fila es el encabezado: no se puede quitar"] := "The first row is the header: it can't be removed"
        m["Adentro de un bloque de código no hay formato"] := "There's no formatting inside a code block"
        m["Los títulos ya van en negrita"] := "Headings are already bold"
        m["Cambiar el enlace"] := "Change the link"
        m["Cambiar"] := "Change"
        m["El cursor ya está adentro de una tabla"] := "The cursor is already inside a table"
        m["Adentro de un bloque de código no se puede"] := "That can't be done inside a code block"
        m["La tabla llegó al máximo de filas"] := "The table reached the maximum number of rows"
        m["La tabla llegó al máximo de 20 columnas"] := "The table reached the maximum of 20 columns"
        m["Esa herramienta no se puede usar adentro de una tabla"] := "That tool can't be used inside a table"
        m["Eso no se puede poner adentro de una tabla"] := "That can't go inside a table"
        m["El texto es demasiado largo para darle formato"] := "The text is too long to format"
        m["Formato Markdown activado"] := "Markdown formatting on"
        m["Texto sin formato: se ven los símbolos"] := "Plain text: symbols are visible"
        m["Se ven los símbolos de Markdown"] := "Markdown symbols are visible"
        m["Vista con formato"] := "Formatted view"
        m["Títulos"] := "Headings"
        m["Listas y citas"] := "Lists and quotes"
        m["Negrita (Ctrl+B)"] := "Bold (Ctrl+B)"
        m["Cursiva (Ctrl+I)"] := "Italic (Ctrl+I)"
        m["Tachado"] := "Strikethrough"
        m["Código"] := "Code"
        m["Enlace (Ctrl+K)"] := "Link (Ctrl+K)"
        m["Tablas"] := "Tables"
        m["Borrar formato"] := "Clear formatting"
        m["Formato"] := "Format"
        m["Buscar (Ctrl+F)"] := "Find (Ctrl+F)"
        m["Ajuste de línea"] := "Word wrap"
        m["Ajustes (Ctrl+,)"] := "Settings (Ctrl+,)"
        m["Nueva pestaña (Ctrl+N)"] := "New tab (Ctrl+N)"
        m["Cambiar entre Markdown y texto sin formato"] := "Switch between Markdown and plain text"
        m["Título"] := "Title"
        m["Subtítulo"] := "Subtitle"
        m["Encabezado"] := "Heading"
        m["Subencabezado"] := "Subheading"
        m["Sección"] := "Section"
        m["Subsección"] := "Subsection"
        m["Cuerpo"] := "Body"
        m["Lista con viñetas"] := "Bulleted list"
        m["Lista numerada"] := "Numbered list"
        m["Lista de tareas"] := "Task list"
        m["Aumentar sangría"] := "Increase indent"
        m["Reducir sangría"] := "Decrease indent"
        m["Cita"] := "Quote"
        m["Línea separadora"] := "Divider line"
        m["Insertar tabla…"] := "Insert table…"
        m["Modificar tabla"] := "Edit table"
        m["Insertar fila arriba"] := "Insert row above"
        m["Insertar fila abajo"] := "Insert row below"
        m["Tab al final"] := "Tab at the end"
        m["Insertar columna a la izquierda"] := "Insert column to the left"
        m["Insertar columna a la derecha"] := "Insert column to the right"
        m["Eliminar fila"] := "Delete row"
        m["Eliminar columna"] := "Delete column"
        m["Eliminar tabla"] := "Delete table"
        m["Escribí números de 1 en adelante"] := "Type numbers from 1 up"
        m["Insertar tabla"] := "Insert table"
        m["Número de columnas"] := "Number of columns"
        m["Cantidad de filas"] := "Number of rows"
        m["Negrita"] := "Bold"
        m["Cursiva"] := "Italic"
        m["Enlace…"] := "Link…"
        m["Borrar la lista"] := "Clear the list"
        m["Archivos de texto (*.txt`; *.log`; *.md`; *.ini`; *.csv`; *.ahk`; *.json`; *.xml`; *.html`; *.css`; *.js`; *.bat)"] := "Text files (*.txt`; *.log`; *.md`; *.ini`; *.csv`; *.ahk`; *.json`; *.xml`; *.html`; *.css`; *.js`; *.bat)"
        m["No se pudo abrir otra ventana"] := "Couldn't open another window"
        m["No hay pestañas cerradas para reabrir"] := "There are no closed tabs to reopen"
        m["Quedaron abiertas las que tienen cambios sin guardar"] := "The ones with unsaved changes stayed open"
        m["¿Guardar los cambios?"] := "Save changes?"
        m["No guardar"] := "Don't save"
        m["Eso es una carpeta, no un archivo"] := "That's a folder, not a file"
        m["No se pudo abrir el archivo"] := "Couldn't open the file"
        m["El archivo no existe."] := "The file doesn't exist."
        m["No parece un archivo de texto: se abrió protegido"] := "It doesn't look like a text file: it was opened protected"
        m["Abrir"] := "Open"
        m["Guardar como"] := "Save as"
        m["No se pudo abrir «Guardar como»"] := "Couldn't open «Save as»"
        m["Windows no mostró el cuadro para elegir dónde guardar. Tu texto sigue acá: probá de nuevo con Ctrl+Mayús+S."] := "Windows didn't show the box to choose where to save. Your text is still here: try again with Ctrl+Shift+S."
        m["El archivo ya existe"] := "The file already exists"
        m["Reemplazar"] := "Replace"
        m["Ese archivo ya está abierto"] := "That file is already open"
        m["Está abierto en otra pestaña. Cerrala o elegí otro nombre."] := "It's open in another tab. Close it or choose another name."
        m["Hay caracteres que se perderían"] := "Some characters would be lost"
        m["El texto tiene caracteres que no existen en ANSI (por ejemplo, emojis). En UTF-8 se conservan todos."] := "The text has characters that don't exist in ANSI (for example, emojis). UTF-8 keeps them all."
        m["Usar UTF-8"] := "Use UTF-8"
        m["Guardar igual"] := "Save anyway"
        m["No se pudo guardar"] := "Couldn't save"
        m["Guardar como…"] := "Save as…"
        m["Guardado"] := "Saved"
        m["Todavía no hay versiones anteriores de este archivo"] := "There are no earlier versions of this file yet"
        m["No se pudo abrir la versión"] := "Couldn't open the version"
        m["Versión anterior: guardala con otro nombre o copiá lo que necesites"] := "Earlier version: save it with another name or copy what you need"
        m["Exportar como HTML"] := "Export as HTML"
        m["Página web (*.html)"] := "Web page (*.html)"
        m["No se pudo exportar"] := "Couldn't export"
        m["Exportado como página web"] := "Exported as a web page"
        m["Todo guardado"] := "All saved"
        m["No se pudo volver a abrir"] := "Couldn't reopen"
        m["El archivo cambió"] := "The file changed"
        m["Quedarme con los míos"] := "Keep mine"
        m["Cargar del disco"] := "Load from disk"
        m["Otro programa cambió el archivo: se volvió a cargar"] := "Another program changed the file: it was reloaded"
        m["No se pudo volver a cargar"] := "Couldn't reload"
        m["No había nada para cambiar"] := "There was nothing to change"
        m["La expresión regular tiene un error"] := "The regular expression has an error"
        m["Escribí qué buscar"] := "Type what to find"
        m["Se siguió desde el principio"] := "Continued from the beginning"
        m["Se siguió desde el final"] := "Continued from the end"
        m["Error en la expresión"] := "Error in the expression"
        m["Sin resultados"] := "No results"
        m["más de 5000"] := "more than 5000"
        m["No hay nada para reemplazar"] := "There is nothing to replace"
        m["Se hizo 1 reemplazo"] := "Made 1 replacement"
        m["Escribí un número de línea"] := "Type a line number"
        m["Ir a la línea"] := "Go to line"
        m["Ir"] := "Go"
        m["Distinguir mayúsculas"] := "Match case"
        m["Palabra completa"] := "Whole word"
        m["Expresión regular"] := "Regular expression"
        m["Reemplazar por"] := "Replace with"
        m["Reemplazar todo"] := "Replace all"
        m["Estadísticas de la selección"] := "Selection statistics"
        m["Estadísticas"] := "Statistics"
        m["menos de 1 minuto"] := "less than 1 minute"
        m["Lectura detenida"] := "Reading stopped"
        m["No hay texto para leer"] := "There is no text to read"
        m["Windows no tiene una voz instalada"] := "Windows doesn't have a voice installed"
        m["Leyendo. Elegilo de nuevo para detener"] := "Reading. Choose it again to stop"
        m["F11 o Esc para volver"] := "F11 or Esc to go back"
        m["No se pudo imprimir"] := "Couldn't print"
        m["No hay ninguna impresora instalada."] := "There is no printer installed."
        m["Enviado a la impresora"] := "Sent to the printer"
        m["Página configurada"] := "Page set up"
        m["No se pudo configurar la página"] := "Couldn't set up the page"
        m["Archivo"] := "File"
        m["Edición"] := "Edit"
        m["Ver"] := "View"
        m["Herramientas"] := "Tools"
        m["Nueva pestaña"] := "New tab"
        m["Nueva pestaña de Markdown"] := "New Markdown tab"
        m["Nueva ventana"] := "New window"
        m["Reabrir la última cerrada"] := "Reopen last closed"
        m["Abrir…"] := "Open…"
        m["Recientes"] := "Recent"
        m["Guardar todo"] := "Save all"
        m["Versiones anteriores"] := "Earlier versions"
        m["Exportar como HTML…"] := "Export as HTML…"
        m["Configurar página…"] := "Page setup…"
        m["Imprimir…"] := "Print…"
        m["Cerrar pestaña"] := "Close tab"
        m["Cerrar ventana"] := "Close window"
        m["Salir"] := "Exit"
        m["Deshacer"] := "Undo"
        m["Rehacer"] := "Redo"
        m["Cortar"] := "Cut"
        m["Copiar"] := "Copy"
        m["Pegar"] := "Paste"
        m["Seleccionar todo"] := "Select all"
        m["Buscar"] := "Find"
        m["Buscar siguiente"] := "Find next"
        m["Buscar anterior"] := "Find previous"
        m["Ir a la línea…"] := "Go to line…"
        m["Fecha y hora"] := "Date and time"
        m["Sin sugerencias"] := "No suggestions"
        m["Omitir por ahora"] := "Ignore for now"
        m["Mayúsculas"] := "Uppercase"
        m["Minúsculas"] := "Lowercase"
        m["Números de línea"] := "Line numbers"
        m["Barra de estado"] := "Status bar"
        m["Modo concentración"] := "Focus mode"
        m["Formato Markdown"] := "Markdown formatting"
        m["Mostrar los símbolos de Markdown"] := "Show Markdown symbols"
        m["Acercar"] := "Zoom in"
        m["Alejar"] := "Zoom out"
        m["Tamaño normal"] := "Default size"
        m["MAYÚSCULAS"] := "UPPERCASE"
        m["minúsculas"] := "lowercase"
        m["Cada Palabra Con Mayúscula"] := "Capitalize Each Word"
        m["Duplicar línea"] := "Duplicate line"
        m["Borrar línea"] := "Delete line"
        m["Subir línea"] := "Move line up"
        m["Bajar línea"] := "Move line down"
        m["Ordenar líneas de la A a la Z"] := "Sort lines A to Z"
        m["Ordenar líneas de la Z a la A"] := "Sort lines Z to A"
        m["Quitar líneas repetidas"] := "Remove duplicate lines"
        m["Quitar líneas vacías"] := "Remove empty lines"
        m["Quitar espacios al final"] := "Trim trailing spaces"
        m["Corrector ortográfico"] := "Spell checker"
        m["Dejar de leer"] := "Stop reading"
        m["Leer en voz alta"] := "Read aloud"
        m["Estadísticas…"] := "Statistics…"
        m["Windows no tiene un diccionario instalado para tu idioma"] := "Windows doesn't have a dictionary installed for your language"
        m["Cerrar las demás"] := "Close the others"
        m["Copiar la ruta"] := "Copy path"
        m["Ruta copiada"] := "Path copied"
        m["Abrir la carpeta"] := "Open folder"
        m["Guardar con"] := "Save with"
        m["Volver a leer como"] := "Reopen as"
        m["Letra"] := "Font"
        m["Con la que se ve y se imprime el texto"] := "The one used to show and print the text"
        m["Tamaño"] := "Size"
        m["También podés acercar con Ctrl y la rueda del mouse"] := "You can also zoom with Ctrl and the mouse wheel"
        m["Las líneas largas siguen en el renglón de abajo"] := "Long lines continue on the next row"
        m["Al costado izquierdo"] := "On the left side"
        m["Línea, columna, palabras, codificación y avisos"] := "Line, column, words, encoding and notices"
        m["Ancho de la tabulación"] := "Tab width"
        m["Cuánto avanza la tecla Tab"] := "How far the Tab key moves"
        m["2 espacios"] := "2 spaces"
        m["4 espacios"] := "4 spaces"
        m["8 espacios"] := "8 spaces"
        m["Tab escribe espacios"] := "Tab types spaces"
        m["En lugar de un carácter de tabulación"] := "Instead of a tab character"
        m["Mantener la sangría"] := "Keep indentation"
        m["Enter empieza a la misma altura que la línea anterior"] := "Enter starts at the same indent as the line above"
        m["Escritura"] := "Writing"
        m["Barra con títulos, negrita, listas y tablas. Se guarda como Markdown"] := "Bar with headings, bold, lists and tables. Saved as Markdown"
        m["Subraya los errores. Clic derecho en la palabra para ver sugerencias"] := "Underlines mistakes. Right-click the word to see suggestions"
        m["Idioma del corrector"] := "Spell checker language"
        m["Los que tenés instalados en Windows"] := "The ones installed in Windows"
        m["Autocorrección"] := "Autocorrect"
        m["Al terminar una palabra, corrige solo los errores que Windows tiene claros"] := "When you finish a word, fixes only the mistakes Windows is sure about"
        m["Archivos"] := "Files"
        m["Guardado automático"] := "Autosave"
        m["Guarda solo, cada pocos segundos, los archivos que ya tienen nombre"] := "Saves files that already have a name every few seconds"
        m["Conserva las últimas 20 versiones de cada archivo que guardás"] := "Keeps the last 20 versions of each file you save"
        m["Archivos recientes"] := "Recent files"
        m["Muestra los últimos que abriste en el menú Archivo"] := "Shows the last ones you opened in the File menu"
        m["Abrir archivos en"] := "Open files in"
        m["Cuando los abrís desde el Explorador"] := "When you open them from File Explorer"
        m["Una pestaña nueva"] := "A new tab"
        m["Una ventana nueva"] := "A new window"
        m["Impresión"] := "Printing"
        m["Nombre del archivo arriba"] := "File name at the top"
        m["En cada hoja impresa"] := "On every printed page"
        m["Número de página abajo"] := "Page number at the bottom"
        m["Los márgenes se cambian en Archivo → Configurar página"] := "Margins are changed in File → Page setup"
        m["Al cerrar"] := "When closing"
        m["Cerrar sin preguntar"] := "Close without asking"
        m["No pregunta nada: al volver está todo como lo dejaste, incluso sin guardar"] := "Doesn't ask anything: when you come back everything is as you left it, even unsaved"
        m["Desactivado: pregunta si querés guardar cada archivo con cambios"] := "Off: asks whether to save each file with changes"
        p.Push(["^Sin título( \d+)?$", "Untitled$1"])
        p.Push(["^Dirección para «(.*)»:$", "Address for “$1”:"])
        p.Push(["^«(.*)» ya no está en el disco$", "“$1” is no longer on disk"])
        p.Push(["^«(.*)» ya no está en el disco\. Guardalo para no perderlo$", "“$1” is no longer on disk. Save it so you don't lose it"])
        p.Push(["^No se pudo volver a abrir «(.*)»$", "Couldn't reopen “$1”"])
        p.Push(["^«(.*)» tiene cambios sin guardar\.$", "“$1” has unsaved changes."])
        p.Push(["^Mezclaba saltos de línea: al guardar quedan todos como (.+)$", (m) => "It had mixed line endings: they will all be saved as " Tr(m[1])])
        p.Push(["^¿Reemplazar «(.*)»\?$", "Replace “$1”?"])
        p.Push(["^Otro programa modificó «(.*)» y vos también tenés cambios sin guardar acá\.$", "Another program changed “$1”, and you also have unsaved changes here."])
        p.Push(["^No se encontró «(.*)»$", "“$1” was not found"])
        p.Push(["^([\d.,]+) de ([\d.,]+) caracteres$", "$1 of $2 characters"])
        p.Push(["^([\d.,]+) (carácter|caracteres)(   ·   ([\d.,]+) (palabra|palabras))?$", (m) => m[1] (m[2] = "carácter" ? " character" : " characters") (m[3] = "" ? "" : "   ·   " m[4] (m[5] = "palabra" ? " word" : " words"))])
        p.Push(["^([\d.,]+) de más de 5000$", "$1 of more than 5000"])
        p.Push(["^([\d.,]+) de ([\d.,]+)$", "$1 of $2"])
        p.Push(["^1 resultado$", "1 result"])
        p.Push(["^(.+) resultados$", (m) => Tr(m[1]) " results"])
        p.Push(["^Se hicieron ([\d.,]+) reemplazos$", "Made $1 replacements"])
        p.Push(["^Palabras: (.*)$", "Words: $1"])
        p.Push(["^Caracteres: (.*)$", "Characters: $1"])
        p.Push(["^Caracteres sin espacios: (.*)$", "Characters without spaces: $1"])
        p.Push(["^Líneas: (.*)$", "Lines: $1"])
        p.Push(["^Líneas con texto: (.*)$", "Lines with text: $1"])
        p.Push(["^Tiempo de lectura: (.*)$", (m) => "Reading time: " Tr(m[1])])
        p.Push(["^1 minuto$", "1 minute"])
        p.Push(["^([\d.,]+) minutos$", "$1 minutes"])
        p.Push(["^Windows no pudo abrir la impresora \(código (.+)\)\.$", "Windows couldn't open the printer (code $1)."])
        p.Push(["^Windows devolvió el código (.+)\.$", "Windows returned code $1."])
        p.Push(["^Página (\d+)$", "Page $1"])
        p.Push(["^Agregar «(.*)» al diccionario$", "Add “$1” to the dictionary"])
        p.Push(["^Lín ([\d.,]+), Col ([\d.,]+)$", "Ln $1, Col $2"])
        p.Push(["^(\d+) puntos$", "$1 pt"])
        p.Push(["^El de tu Windows: (.+)$", "The Windows one: $1"])
        p.Push(["^Abrir los \.txt con (.+)$", "Open .txt files with $1"])
        p.Push(["^(.*)Mayús(.*)$", (m) => (m[1] ~= "^(Ctrl\+|Alt\+)*$" ? m[1] "Shift" m[2] : m[0])])
        p.Push(["^Acrílico de Windows (\d+) \(compilación (\d+)\)$", "Windows $1 acrylic (build $2)"])
        p.Push(["^Esta versión de Windows \(compilación (\d+)\) no lo tiene: se usa el propio$", "This Windows version (build $1) doesn't have it: the app's own glass is used"])
        p.Push(["^Listo: se actualizó a la versión (.+)$", "Done: updated to version $1"])
        p.Push(["^GitHub no respondió bien \((.+)\)\. Probá más tarde$", "GitHub didn't respond properly ($1). Try again later"])
        p.Push(["^Hay una versión nueva, la (.+)\. Tocá el botón de arriba para actualizar$", "Version $1 is out. Click the button at the top to update"])
        p.Push(["^Versión (.+) disponible$", "Version $1 available"])
        p.Push(["^Versión (.+)$", "Version $1"])
        p.Push(["^Última búsqueda: (.+)$", "Last check: $1"])
        p.Push(["^Actualizar a la (.+)$", "Update to $1"])
        p.Push(["^Algo falló y quedó anotado: (.*)$", "Something went wrong and was logged: $1"])
        p.Push(["^Los cambios se aplican al instante y quedan guardados\.  ·  Versión (.+)$", "Changes apply instantly and are saved.  ·  Version $1"])
        p.Push(["^(\d+) %$", "$1 %"])
    }
}

; ══════════════════════════ APLICACIÓN ════════════════════════════════
class App {
    static nombre := "Bloc Moderno", version := "1.6.0", dir := A_AppData "\BlocModerno", interno := "BlocModerno·Principal"
    static hojas := [], act := 0, vista := "edit", eds := Map(), foco := "", hits := [], hitsN := [], clips := [], sobre := "", presion := ""
    static anim := Map(), scr := Map(), lim := Map(), limV := Map(), pop := 0, dlg := 0, avisoT := "", parpadeo := true, fijada := false
    static activa := true, arrastre := 0, tPrev := 0, cursorI := false, hwnd := 0, maxi := false, mx := 0, my := 0, dt := 16
    static sigue := false, animando := false, escUsada := 0, pintando := false, repinta := false, sucio := "todo", previo := "", rects := Map(), zona := 0
    static animV := true, escala := 100, dpi := 96, listo := false
    static fuente := "Consolas", tamF := 12, tabN := 4, tabEsp := false, sangria := true, ajuste := true, numeros := false, verEst := true, zoomT := 100, recordar := false
    static ranura := 1, fmtOn := true, simbolos := false, orto := true, autoC := true, idiomaO := "", autoG := false, versOn := true, recOn := true, abrirV := false, impCab := true, impPag := true, conc := false, cerradas := [], voz := 0, pag := 0
    static margen := [2000, 2000, 2000, 2000], orient := ""
    static buscar := false, reemp := false, bMay := false, bEnt := false, bReg := false, bCuenta := "", recientes := []
    static visto := "", H := {h: 0}
    static Doc => this.act ? this.hojas[this.act] : 0
    ; un error inesperado no corta el trabajo: queda anotado y se sigue
    static Fallo(e, modo) {
        try FileAppend(A_Now "  " this.version "  " Type(e) ": " e.Message " | " e.Extra " | " e.What " L" e.Line "`n", this.dir "\errores.txt", "UTF-8")
        this.pintando := false, this.clips := []            ; que la ventana se pueda volver a dibujar
        try SetTimer(() => this.Refresca(), -50)
        try this.Aviso("Algo falló y quedó anotado: " e.Message)
        return 1
    }
    static Falla(t) {
        throw Error(t)
    }

    ; ── Arranque ───────────────────────────────────────────────────────
    static Start() {
        try DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
        rutas := []
        nueva := false
        for a in A_Args {
            if (a = "/nueva") {
                nueva := true
                continue
            }
            loop files a
                rutas.Push(A_LoopFileFullPath)
        }
        if (!nueva && this.PasaAOtra(rutas))
            ExitApp()
        if nueva                                            ; otra ventana: ocupa el primer lugar libre
            loop 20 {
                DllCall("CreateMutexW", "ptr", 0, "int", 0, "wstr", "BlocModerno_Unico" (A_Index = 1 ? "" : A_Index), "ptr")
                if (A_LastError != 183) {
                    this.ranura := A_Index
                    break
                }
            }
        WinSetTitle(this.interno (this.ranura = 1 ? "" : this.ranura), A_ScriptHwnd), OnMessage(0x4A, ObjBindMethod(this, "MCopia"))
        OnError(ObjBindMethod(this, "Fallo")), this.Lee(), Gfx.Init(), DllCall("LoadLibrary", "str", "Msftedit.dll", "ptr")
        this.gui := Gui("+Caption +Resize +MinimizeBox +MaximizeBox -DPIScale +0x02000000", this.nombre)
        this.gui.BackColor := "000000", this.hwnd := this.gui.Hwnd
        dpi := 0
        try dpi := DllCall("GetDpiForWindow", "ptr", this.hwnd, "uint")
        this.dpi := dpi ? dpi : A_ScreenDPI, Gfx.esc := this.dpi / 96 * this.escala / 100
        for par in [[0x0F, "MPinta"], [0x14, "MBorra"], [0x83, "MCalcula"], [0x84, "MZona"], [0x86, "MActivaNC"], [0x24, "MLimites"], [0x46, "MUbica"], [0x47, "MPosCambiada"], [0x85, "MSinMarco"], [0xAE, "MSinMarco"], [0xAF, "MSinMarco"], [0x112, "MSistema"], [0x03, "MMovida"], [0x05, "MTam"], [0x06, "MActiva"]
            , [0x200, "MMueve"], [0x2A3, "MSale"], [0x2A2, "MSale"], [0x201, "MBaja"], [0x203, "MBaja"], [0x202, "MSube"], [0x204, "MDer"], [0x205, "MDerSube"], [0x207, "MMedio"], [0x20A, "MRueda"], [0x20E, "MRuedaH"]
            , [0xA0, "MNcMueve"], [0xA1, "MNcBaja"], [0xA2, "MNcSube"], [0xA3, "MNcBaja"], [0x100, "MTecla"], [0x104, "MTecla"], [0x102, "MLetra"], [0x07, "MFoco"], [0x111, "MOrden"]
            , [0x20, "MCursor"], [0x0C, "MSinRepinte"], [0x80, "MSinRepinte"], [0x2E0, "MDpi"], [0x1A, "MCambio"], [0x215, "MSuelta"]]
            OnMessage(par[1], ObjBindMethod(this, par[2]), 3)
        this.Cubre(true)                                     ; antes del primer cálculo y del material
        this.gui.OnEvent("Close", (*) => (this.Cierra(), 1)), this.gui.OnEvent("DropFiles", (g, c, L, *) => this.AbreVarios(L))
        OnExit(ObjBindMethod(this, "Sale"))
        for k in ["busca", "reemp", "ir", "url"]
            this.eds[k] := Ed()
        Tema.Aplica(this.hwnd), this.Icono()
        if this.fijada
            WinSetAlwaysOnTop(1, this.hwnd)
        for k, m in Map("fCuadro", "Refresca", "fAnima", "Anima", "fAviso", "FinAviso", "fSesion", "GuardaSesion", "fCuenta", "Recuenta", "fExt", "MiraDisco", "fPost", "Sincro", "fMd", "MiraMd", "fOrto", "MiraOrto", "fAcom", "AcomodaYa", "fAyuda", "Ayuda")
            this.%k% := ObjBindMethod(this, m)
        this.gui.Show("Hide")
        MonitorGetWorkArea(, &ml, &mt, &mr, &mb), w := Min(this.anchoIni, mr - ml), h := Min(this.altoIni, mb - mt)
        DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", 0, "int", ml + (mr - ml - w) // 2, "int", mt + (mb - mt - h) // 2, "int", w, "int", h, "uint", 0x34)
        this.Acomoda(), this.listo := true, mal := this.LeeSesion(this.sesion)
        if (this.ranura = 1)
            this.Rescata()
        for r in rutas
            this.Abre(r)
        if !this.hojas.Length
            this.Nueva()
        this.VeHoja(this.act)
        this.Presenta(this.maxIni), DllCall("SetForegroundWindow", "ptr", this.hwnd)
        SetTimer(ObjBindMethod(this, "Late"), 530), SetTimer(ObjBindMethod(this, "Vigila"), 40), SetTimer(this.fSesion, 4000), Actualiza.Ini("BlocModerno", this.ranura = 1)
        if mal
            this.Aviso(mal)
        if (this.idioma = "")                               ; la primera vez: que elija el idioma
            SetTimer(() => this.EligeIdioma(), -400)
    }
    static Cubre(si) {                                       ; DWMWA_CLOAK
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.hwnd, "uint", 13, "int*", si ? 1 : 0, "uint", 4)
    }
    static EligeIdioma() {
        a := [["Español", () => this.PonIdioma(1)], ["English", () => this.PonIdioma(2)]]
        if (Lengua.Sistema() = "en")                        ; el de Windows va primero, resaltado
            a := [a[2], a[1]]
        this.Pregunta("Idioma · Language", "Elegí el idioma del programa. Lo podés cambiar en Ajustes.`nChoose the language for the app. You can change it in Settings.", a)
    }
    static PonIdioma(i) {
        this.idioma := Lengua.codigos[i], Lengua.Pon(this.idioma), this.GuardaCfg(), this.Titular(), this.Acomoda(), this.Refresca()
    }
    static PuedeCerrar() {
        if this.dlg
            this.Aviso("Primero respondé la pregunta que está abierta")
        return !this.dlg
    }
    ; para actualizar: guarda todo como está, también lo que no tiene archivo, y al volver aparece igual
    static CierraYa() {
        try this.GuardaCfg()
        this.GuardaSesion(), this.Muere()
    }
    ; si ya hay una ventana abierta, le pasa los archivos y esta copia se cierra
    static PasaAOtra(rutas) {
        DllCall("CreateMutexW", "ptr", 0, "int", 0, "wstr", "BlocModerno_Unico", "ptr")
        if (A_LastError != 183)
            return false
        h := 0
        loop 50 {
            if (h := DllCall("FindWindowW", "wstr", "AutoHotkey", "wstr", this.interno, "ptr"))
                break
            Sleep(100)
        }
        if !h
            return false
        s := ""
        for r in rutas
            s .= r "`n"
        DllCall("GetWindowThreadProcessId", "ptr", h, "uint*", &pid := 0), DllCall("AllowSetForegroundWindow", "uint", pid)
        cd := Buffer(24, 0), NumPut("ptr", 0x424C4F43, "uint", StrLen(s) * 2 + 2, cd), NumPut("ptr", StrPtr(s), cd, 16)
        DllCall("SendMessageTimeoutW", "ptr", h, "uint", 0x4A, "ptr", 0, "ptr", cd, "uint", 2, "uint", 5000, "ptr*", &q := 0)
        return q = 1
    }
    static MCopia(w, l, m, h) {
        if (NumGet(l, 0, "ptr") != 0x424C4F43 || !this.listo)
            return
        s := StrGet(NumGet(l, 16, "ptr"), "UTF-16"), lista := StrSplit(Trim(s, "`n"), "`n")
        if (s = "/cerrar`n")
            SetTimer(() => this.Cierra(), -1)
        else
            SetTimer(() => this.Recibe(lista), -1), SetTimer(() => Actualiza.AlVolver(), -800)
        return 1
    }
    static Lanza(rutas := "") {                             ; abre otra ventana del programa
        s := A_IsCompiled ? '"' A_ScriptFullPath '" /nueva' : '"' A_AhkPath '" "' A_ScriptFullPath '" /nueva'
        if (rutas is Array)
            for r in rutas
                s .= r = "" ? "" : ' "' r '"'
        try Run(s)
        catch
            this.Aviso("No se pudo abrir otra ventana")
    }
    static CierraTodas(*) {                                 ; Salir: les avisa a las demás ventanas y se cierra
        loop 20
            if (A_Index != this.ranura && (h := DllCall("FindWindowW", "wstr", "AutoHotkey", "wstr", this.interno (A_Index = 1 ? "" : A_Index), "ptr"))) {
                s := "/cerrar`n", cd := Buffer(24, 0), NumPut("ptr", 0x424C4F43, "uint", StrLen(s) * 2 + 2, cd), NumPut("ptr", StrPtr(s), cd, 16)
                DllCall("SendMessageTimeoutW", "ptr", h, "uint", 0x4A, "ptr", 0, "ptr", cd, "uint", 2, "uint", 2000, "ptr*", &q := 0)
            }
        this.Cierra()
    }
    static Recibe(L) {
        if (this.abrirV && L.Length && L[1] != "" && !(this.hojas.Length = 1 && this.Doc.ruta = "" && this.Doc.Vacia))
            return this.Lanza(L)
        if DllCall("IsIconic", "ptr", this.hwnd)
            this.Estado(9)
        DllCall("SetForegroundWindow", "ptr", this.hwnd), this.AbreVarios(L)
    }
    static AbreVarios(L) {
        if this.dlg
            return this.Aviso("Primero respondé la pregunta que está abierta")
        this.pop := 0
        for r in L
            if (r != "" && !this.dlg)
                this.Abre(r)
        this.Refresca()
    }
    static Icono() {
        try {
            if A_IsCompiled {
                h1 := LoadPicture(A_ScriptFullPath, "Icon1 w32 h32", &t), h2 := LoadPicture(A_ScriptFullPath, "Icon1 w16 h16", &t)
                SendMessage(0x80, 1, h1, , this.hwnd), SendMessage(0x80, 0, h2, , this.hwnd)
            } else if FileExist(A_ScriptDir "\BlocModerno.ico") {
                TraySetIcon(A_ScriptDir "\BlocModerno.ico")
                SendMessage(0x80, 1, LoadPicture(A_ScriptDir "\BlocModerno.ico", "w32 h32", &t), , this.hwnd)
            }
        }
    }

    ; ── Ajustes y sesión ───────────────────────────────────────────────
    static fuentes := ["Consolas", "Cascadia Mono", "Cascadia Code", "Courier New", "Lucida Console", "Segoe UI", "Calibri", "Arial", "Verdana", "Times New Roman", "Georgia"]
    static tams := [8, 9, 10, 11, 12, 14, 16, 18, 20, 24, 28, 36]
    static Ent(v, d, a, b) => IsInteger(v) ? Max(a, Min(b, Integer(v))) : d
    static Lee() {
        f := this.dir "\config.ini"
        L := (k, d) => IniRead(f, "general", k, d)
        this.idioma := L("idioma", ""), Lengua.Pon(this.idioma = "" ? Lengua.Sistema() : this.idioma)   ; vacío: todavía no lo eligió
        Tema.motor := L("motor", "Automático"), Tema.motor := Tema.motor = "Windows" || Tema.motor = "Fondo de pantalla" ? Tema.motor : "Automático", Tema.material := L("material", "Acrílico"), Tema.modo := L("modo", "Sistema"), Tema.acento := L("acento", "Sistema"), Tema.intens := L("intensidad", "Normal"), Tema.tono := L("tono", "") = "Grafito" ? "Grafito" : "Predeterminado"
        Tema.material := Tema.materiales[this.Ind(Tema.materiales, Tema.material, 3)]
        Tema.LeeVidrio(L)
        if (Tema.acento != "Sistema" && !Tema.colores.Has(Tema.acento))
            Tema.acento := "Sistema"
        Gfx.letra := L("letra", "Nítido"), this.fijada := L("siempre", 0) = 1, this.animV := L("animaciones", 1) = 1
        this.escala := this.Ent(L("interfaz", 100), 100, 90, 125), this.fuente := L("fuente", "Consolas"), this.tamF := this.Ent(L("tamano", 12), 12, 6, 72)
        this.tabN := this.Ent(L("tab", 4), 4, 1, 16), this.tabEsp := L("tabespacios", 0) = 1, this.sangria := L("sangria", 1) = 1, this.ajuste := L("ajuste", 1) = 1
        this.numeros := L("numeros", 0) = 1, this.verEst := L("estado", 1) = 1, this.zoomT := this.Ent(L("zoom", 100), 100, 20, 500), this.recordar := L("sinpreguntar", 0) = 1
        this.anchoIni := this.Ent(L("ancho", ""), Round(1000 * A_ScreenDPI / 96), 480, 9999), this.altoIni := this.Ent(L("alto", ""), Round(660 * A_ScreenDPI / 96), 400, 9999), this.maxIni := L("maximizada", 0) = 1
        for k, d in Map("fmtOn", 1, "orto", 1, "autoC", 1, "autoG", 0, "versOn", 1, "recOn", 1, "abrirV", 0, "impCab", 1, "impPag", 1, "simbolos", 0)
            this.%k% := L(k, d) = 1
        this.idiomaO := L("idiomacorrector", ""), m := StrSplit(L("margenes", ""), ",")
        if (m.Length = 4)
            loop 4
                this.margen[A_Index] := this.Ent(m[A_Index], 2000, 0, 15000)
        loop 10
            if ((r := IniRead(f, "recientes", A_Index, "")) != "")
                this.recientes.Push(r)
    }
    static GuardaCfg() {
        f := this.dir "\config.ini", DirCreate(this.dir)
        if !FileExist(f)
            FileAppend("", f, "UTF-16")
        d := Map("motor", Tema.motor, "material", Tema.material, "modo", Tema.modo, "acento", Tema.acento, "intensidad", Tema.intens, "tono", Tema.tono, "letra", Gfx.letra, "siempre", this.fijada, "animaciones", this.animV
            , "interfaz", this.escala, "fuente", this.fuente, "tamano", this.tamF, "tab", this.tabN, "tabespacios", this.tabEsp, "sangria", this.sangria, "ajuste", this.ajuste
            , "numeros", this.numeros, "estado", this.verEst, "zoom", this.zoomT, "sinpreguntar", this.recordar, "maximizada", this.maxi, "idioma", this.idioma)
        if (!this.maxi && !WinGetMinMax(this.hwnd)) {
            WinGetPos(, , &w, &h, this.hwnd)
            d["ancho"] := w, d["alto"] := h
        }
        for k in ["fmtOn", "orto", "autoC", "autoG", "versOn", "recOn", "abrirV", "impCab", "impPag", "simbolos"]
            d[k] := this.%k% ? 1 : 0
        d["idiomacorrector"] := this.idiomaO, m := this.margen, d["margenes"] := m[1] "," m[2] "," m[3] "," m[4]
        Tema.GuardaVidrio(d)
        for k, v in d
            IniWrite(v, f, "general", k)
        loop 10
            if (A_Index <= this.recientes.Length)
                IniWrite(this.recientes[A_Index], f, "recientes", A_Index)
            else
                IniDelete(f, "recientes", A_Index)
    }
    ; La sesión guarda qué pestañas hay y una copia de todo lo que no está guardado, también cada pocos segundos por si se corta la luz
    static sesion => this.dir "\sesion" (this.ranura = 1 ? "" : this.ranura)
    static idxPrev := ""
    static GuardaSesion(*) {
        if !this.listo
            return
        if this.autoG
            this.AutoGuarda()
        try {
            DirCreate(this.sesion), s := "", usados := Map()
            for t in this.hojas {
                if (t.tirar || t.ruta = "" && t.Vacia)
                    continue
                if t.mod {
                    if (!t.borr || t.borr != t.ver)
                        v := t.ver, Arch.Segura(this.sesion "\b" t.id ".txt", t.Origen()), t.borr := v
                    usados["b" t.id ".txt"] := 1
                }
                q := t.Sel
                for v in [t.id, t.ruta, t.nom, t.cod, t.eol, t.mod ? 1 : 0, q[1], q[2], t.S(0xCE), t.fecha, t.peso, t.bin ? 1 : 0, A_Index = this.act ? 1 : 0, t.md ? 1 : 0]
                    s .= (A_Index = 1 ? "" : "`t") v
                s .= "`n"
            }
            if (s != this.idxPrev)
                Arch.Segura(this.sesion "\indice.txt", s), this.idxPrev := s
            loop files this.sesion "\b*.txt"                ; borradores que ya no hacen falta
                if !usados.Has(A_LoopFileName)
                    FileDelete(A_LoopFileFullPath)
        }
    }
    ; lo que quedó de otras ventanas ya cerradas se suma a esta
    static Rescata() {
        loop files this.dir "\sesion*", "D" {
            if !RegExMatch(A_LoopFileName, "^sesion(\d+)$", &g)
                continue
            if (h := DllCall("OpenMutexW", "uint", 0x100000, "int", 0, "wstr", "BlocModerno_Unico" g[1], "ptr")) {
                DllCall("CloseHandle", "ptr", h)            ; esa ventana sigue abierta
                continue
            }
            d := A_LoopFileFullPath, n := this.hojas.Length, a := this.act, mal := this.LeeSesion(d, false)
            this.act := a ? a : this.hojas.Length, this.idxPrev := "", this.GuardaSesion()
            if (mal = "" && FileExist(this.sesion "\indice.txt")) {
                try FileDelete(d "\*.txt")
                try DirDelete(d)
            }
        }
    }
    static LeeSesion(dir, propia := true) {
        f := dir "\indice.txt", mal := "", act := 0
        if !FileExist(f)
            return ""
        L := StrSplit(Trim(FileRead(f, "UTF-8"), "`r`n"), "`n", "`r"), mx := 0
        for r in L
            if (q := StrSplit(r, "`t")).Length >= 13
                mx := Max(mx, Integer(q[1]))
        Hoja.sig := Max(Hoja.sig, mx)                       ; los borradores nuevos no pisan a los guardados
        for r in L {
            q := StrSplit(r, "`t")
            if (q.Length < 13)
                continue
            try {
                b := dir "\b" q[1] ".txt"
                if (q[6] = "1" ? !FileExist(b) : !FileExist(q[2])) {
                    mal := "«" q[3] "» ya no está en el disco"
                    continue
                }
                if !propia {                                ; ya está abierto acá y no tiene cambios
                    ya := false
                    for x in this.hojas
                        ya := ya || q[6] != "1" && x.ruta != "" && x.ruta = q[2]
                    if ya
                        continue
                }
                t := Hoja(q[3], q.Length > 13 ? q[14] = "1" : false)
                if (q[6] = "1") {
                    t.ruta := q[2], t.cod := q[4], t.eol := q[5], t.fecha := q[10], t.peso := q[11], t.bin := q[12] = "1"
                    t.Pon(FileRead(b, "UTF-8")), t.mod := true, t.guardado := ""
                    if propia
                        t.id := Integer(q[1]), t.borr := t.ver
                } else
                    this.Carga(t, q[2], q[4])
                n := t.Largo(), t.PonSel(Min(n, Integer(q[7])), Min(n, Integer(q[8])), false), t.S(0xB6, 0, Integer(q[9]) - t.S(0xCE))
                this.hojas.Push(t)
                if (q[13] = "1")
                    act := this.hojas.Length
            } catch
                mal := "No se pudo volver a abrir «" q[3] "»"
        }
        this.act := this.hojas.Length ? (act ? act : this.hojas.Length) : 0
        return mal
    }
    static Sale(motivo, *) {
        if !this.listo
            return
        this.Cubre(true)                                     ; desaparece en el acto, sin pasar por blanco
        ; si algo se traba mientras se guarda, a los 8 segundos Windows cierra el programa igual. Los borradores ya están en el disco
        DllCall("CreateTimerQueueTimer", "ptr*", &x := 0, "ptr", 0, "ptr", DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandleW", "wstr", "kernel32", "ptr"), "astr", "TerminateProcess", "ptr"), "ptr", -1, "uint", 8000, "uint", 0, "uint", 8)
        try this.GuardaCfg()
        if (this.Pregunta1 && motivo != "Logoff" && motivo != "Shutdown")
            for t in this.hojas                             ; ya se preguntó por cada una
                t.tirar := true
        this.GuardaSesion(), this.Muere()
    }
    ; Con todo ya guardado, termina el proceso en el acto. Dejar que Windows desarme el editor y el corrector uno por uno podía colgarlo
    static Muere() {
        this.Cubre(true), DllCall("ShowWindow", "ptr", this.hwnd, "int", 0)
        try DllCall("ole32\OleFlushClipboard")              ; lo copiado sigue disponible al cerrar
        DllCall("TerminateProcess", "ptr", -1, "uint", 0)
    }
    ; ¿hay que preguntar al cerrar? También en ventanas extra mientras la principal sigue abierta
    static Pregunta1 => !this.recordar || this.ranura > 1 && DllCall("FindWindowW", "wstr", "AutoHotkey", "wstr", this.interno, "ptr") != 0
    static Cierra(*) {
        if this.dlg
            return this.Refresca()
        this.GuardaSesion()
        if this.Pregunta1
            for t in this.hojas
                if (t.mod && !t.tirar && !(t.ruta = "" && t.Vacia)) {
                    this.VeHoja(A_Index)
                    if DllCall("IsIconic", "ptr", this.hwnd)
                        this.Estado(9)
                    return this.PreguntaCierre(t)
                }
        ExitApp()
    }

    ; ── Pestañas y archivos ────────────────────────────────────────────
    static Nueva(md := false, *) {
        n := 1, us := Map()
        for t in this.hojas
            if (t.ruta = "")
                us[t.nom] := 1
        while us.Has(n = 1 ? "Sin título" : "Sin título " n)
            n++
        this.hojas.Push(Hoja(n = 1 ? "Sin título" : "Sin título " n, md)), this.VeHoja(this.hojas.Length)
        return this.Doc
    }
    static VeHoja(i, *) {
        if !this.hojas.Length
            return
        this.pop := 0, i := Max(1, Min(this.hojas.Length, i)), t := this.hojas[i]
        if (this.H.h && this.H.h != t.h)
            DllCall("ShowWindow", "ptr", this.H.h, "int", 0)
        this.act := i, this.vista := "edit", this.H := {h: 0}, this.verPest := true
        this.foco := this.dlg ? this.dlg.campo : "", this.Titular(), this.Acomoda(), this.Refresca(), Orto.mal := [], SetTimer(this.fOrto, -200), SetTimer(this.fMd, -30), SetTimer(this.fCuenta, -50), SetTimer(this.fExt, -200)
    }
    static Titular() {
        if (t := this.Doc)
            t.Titulo(), WinSetTitle((t.mod ? "● " : "") (t.ruta = "" ? Tr(t.tit) : t.tit) " - " this.nombre, this.hwnd)
    }
    static Salta(d) => this.VeHoja(Mod(this.act - 1 + d + this.hojas.Length, this.hojas.Length) + 1)
    static CierraHoja(i, *) {
        if (i < 1 || i > this.hojas.Length)
            return
        t := this.hojas[i]
        if (t.mod && !(t.ruta = "" && t.Vacia)) {
            this.VeHoja(i)
            return this.PreguntaGuardar(t, () => this.Quita(t), () => this.Quita(t))
        }
        this.Quita(t)
    }
    static Quita(t) {
        for q in this.hojas
            if (q == t) {
                ultima := this.hojas.Length = 1
                if (t.ruta != "" || !t.Vacia)
                    this.cerradas.Push({nom: t.nom, ruta: t.ruta, tx: t.mod || t.ruta = "" ? t.Origen() : "", md: t.md, mod: t.mod}), this.cerradas.Length > 10 ? this.cerradas.RemoveAt(1) : 0
                if ultima {                                 ; cerrar la única pestaña cierra el programa
                    t.tirar := true, t.mod := false
                    return this.Cierra()
                }
                this.hojas.RemoveAt(A_Index)
                if (this.H.h = t.h)
                    this.H := {h: 0}
                DllCall("ShowWindow", "ptr", t.h, "int", 0), DllCall("DestroyWindow", "ptr", t.h)
                this.VeHoja(this.act > A_Index || this.act > this.hojas.Length ? this.act - 1 : this.act)
                return
            }
    }
    static Reabre1(*) {                                     ; Ctrl+Mayús+T: la última pestaña cerrada
        if !this.cerradas.Length
            return this.Aviso("No hay pestañas cerradas para reabrir")
        c := this.cerradas.Pop()
        if (c.ruta != "" && !c.mod)
            return this.Abre(c.ruta)
        t := Hoja(c.nom, c.md), t.Pon(c.tx), t.mod := true, t.guardado := Chr(1), this.hojas.Push(t), this.VeHoja(this.hojas.Length)
        if (c.ruta != "" && FileExist(c.ruta))
            t.ruta := c.ruta, this.Anota(t)
        this.Titular()
    }
    static CierraOtras(*) {
        t := this.Doc, i := this.hojas.Length, quedan := false
        while i > 0 {
            q := this.hojas[i--]
            if (q != t && !q.mod)
                this.Quita(q)
            else if (q != t)
                quedan := true
        }
        for q in this.hojas
            if (q == t)
                this.VeHoja(A_Index)
        if quedan
            this.Aviso("Quedaron abiertas las que tienen cambios sin guardar")
    }
    static PreguntaCierre(t) => this.PreguntaGuardar(t, () => this.Cierra(), () => (t.tirar := true, this.Cierra()), () => this.Desiste())
    static Desiste() {                                      ; se canceló el cierre: vuelve a cuidar lo que se había descartado
        for t in this.hojas
            if t.tirar
                t.tirar := false, t.borr := false
        this.GuardaSesion()
    }
    static PreguntaGuardar(t, si, no, cancela := 0) {
        guardar() {
            if (!this.Guarda(t, si) && !this.dlg && cancela)
                cancela.Call()                              ; se cerró «Guardar como» sin elegir
        }
        t.Titulo(), this.Pregunta("¿Guardar los cambios?", "«" t.tit "» tiene cambios sin guardar.", [["Guardar", guardar], ["No guardar", no], ["Cancelar", cancela]])
    }
    static Carga(t, ruta, fuerza := "") {
        q := Arch.Lee(ruta, fuerza)
        SplitPath(ruta, &n, , &ex), md := this.fmtOn && (ex = "md" || ex = "markdown") && StrLen(q.t) < 300000
        if (t.md != md && (!t.HasOwnProp("fijo") || t.ruta != ruta))
            t.PonMd(md)
        t.ruta := ruta, t.nom := n, t.cod := q.cod, t.eol := q.eol, t.bin := q.bin
        if !t.HasOwnProp("lang0")                           ; cómo venía el editor
            t.lang0 := t.S(0x479)
        t.S(0x478, 0, q.bin ? 0 : t.lang0)                  ; en algo que no es texto, no busca otra fuente para cada carácter raro: era lentísimo
        igual := t.Pon(q.t), t.bin := t.bin || !igual       ; si el editor cambió algo, no se deja guardar encima
        t.mod := false, t.guardado := t.Rico ? "" : t.Texto, t.tirar := false, this.Anota(t)
        return q
    }
    static Anota(t) {
        try t.fecha := FileGetTime(t.ruta, "M"), t.peso := FileGetSize(t.ruta)
    }
    static Abre(ruta) {
        if DirExist(ruta)
            return this.Aviso("Eso es una carpeta, no un archivo")
        loop files ruta
            ruta := A_LoopFileFullPath
        for t in this.hojas
            if (t.ruta != "" && t.ruta = ruta)
                return this.VeHoja(A_Index)
        a := this.Doc, reusa := a && a.ruta = "" && a.Vacia && !a.mod
        try {
            t := reusa ? a : Hoja()
            q := this.Carga(t, ruta)
        } catch Error as e {
            if (IsSet(t) && !reusa)
                DllCall("DestroyWindow", "ptr", t.h)
            return this.Mensaje("No se pudo abrir el archivo", ruta "`n`n" (FileExist(ruta) ? this.Motivo(e) : "El archivo no existe."))
        }
        if !reusa
            this.hojas.Push(t), this.VeHoja(this.hojas.Length)
        else
            this.VeHoja(this.act)
        t.PonSel(0), this.Reciente(ruta)
        if t.bin
            this.Aviso("No parece un archivo de texto: se abrió protegido")
        else if q.mixto
            this.Aviso("Mezclaba saltos de línea: al guardar quedan todos como " Arch.nomE[t.eol])
    }
    static Motivo(e) => InStr(Type(e), "OSError") ? RegExReplace(e.Message, "^\(\d+\)\s*") : e.Message
    static Reciente(ruta) {
        for r in this.recientes
            if (r = ruta) {
                this.recientes.RemoveAt(A_Index)
                break
            }
        if !this.recOn
            return
        this.recientes.InsertAt(1, ruta)
        while (this.recientes.Length > 10)
            this.recientes.Pop()
    }
    static filtro := "Archivos de texto (*.txt; *.log; *.md; *.ini; *.csv; *.ahk; *.json; *.xml; *.html; *.css; *.js; *.bat)"
    static AbreDialogo(*) {
        this.gui.Opt("+OwnDialogs"), d := ""
        if ((t := this.Doc) && t.ruta != "")
            SplitPath(t.ruta, , &d)
        this.pop := 0, this.Refresca()
        this.AbreVarios(FileSelect("M3", d, Tr("Abrir")))
    }
    ; luego: qué hacer si se guardó bien
    static Guarda(t := 0, luego := 0, *) {
        t := t is Hoja ? t : this.Doc
        if (t.ruta = "" || t.bin)
            return this.GuardaComo(t, luego)
        return this.Graba(t, t.ruta, t.cod, luego)
    }
    static GuardaComo(t := 0, luego := 0, *) {
        t := t is Hoja ? t : this.Doc, this.gui.Opt("+OwnDialogs")
        ex := t.md ? ".md" : ".txt", nom := t.ruta != "" ? t.ruta : A_MyDocuments "\" Trim(RegExReplace(this.Propuesto(t, true), '[\\/:*?"<>|\x00-\x1F]', "")) ex
        this.pop := 0, this.Refresca(), z := A_TickCount, r := FileSelect("S16", nom, Tr("Guardar como"))
        if (r = "" && A_TickCount - z < 250) {              ; nadie cancela tan rápido: el cuadro no llegó a abrirse
            r := FileSelect("S16", A_MyDocuments "\" Tr("Nota") " " FormatTime(, "yyyy-MM-dd HH.mm") ex, Tr("Guardar como"))
            if (r = "" && A_TickCount - z < 500)
                this.Mensaje("No se pudo abrir «Guardar como»", "Windows no mostró el cuadro para elegir dónde guardar. Tu texto sigue acá: probá de nuevo con Ctrl+Mayús+S.")
        }
        if (r = "")
            return false
        SplitPath(r, , , &ex)
        if (ex = "") {
            r .= t.md ? ".md" : ".txt"
            if FileExist(r) {
                this.Pregunta("El archivo ya existe", "¿Reemplazar «" r "»?", [["Reemplazar", () => this.Graba(t, r, t.cod, luego)], ["Cancelar", 0]])
                return false
            }
        }
        for q in this.hojas
            if (q != t && q.ruta = r) {
                this.Mensaje("Ese archivo ya está abierto", "Está abierto en otra pestaña. Cerrala o elegí otro nombre.")
                return false
            }
        return this.Graba(t, r, t.cod, luego)
    }
    static Propuesto(t, tr := false) {                      ; nombre sugerido: la primera línea escrita
        if (InStr(t.nom, "Sin título") = 1)
            return (t.Titulo(), r := RTrim(t.tit, " .…"), tr && r ~= "^Sin título( \d+)?$" ? Tr(r) : r)
        s := Trim(RegExReplace(Sano(t.Rango(0, Min(t.Largo(), 200))), "s)^\s*([^\r]*).*$", "$1"))
        if t.md
            s := Trim(t.Rico ? RegExReplace(Rico.Visto(s), Rico.rePre) : Md.Pelado(s))
        return s = "" ? (tr ? Tr(t.nom) : t.nom) : RTrim(SubStr(s, 1, 40), " .")
    }
    static Graba(t, ruta, cod, luego := 0, igual := false) {
        try {
            tx := t.Origen(), b := Arch.Codifica(tx, cod, t.eol, &perdida)
            if (perdida && !igual) {
                this.Pregunta("Hay caracteres que se perderían", "El texto tiene caracteres que no existen en ANSI (por ejemplo, emojis). En UTF-8 se conservan todos."
                    , [["Usar UTF-8", () => this.Graba(t, ruta, "UTF-8", luego)], ["Guardar igual", () => this.Graba(t, ruta, cod, luego, true)], ["Cancelar", 0]])
                return false
            }
            if (t.mod)                                      ; copia de seguridad por si falla a mitad de camino
                try DirCreate(this.sesion), Arch.Segura(this.sesion "\b" t.id ".txt", tx), t.borr := t.ver
            this.GuardaVer(ruta, b), Arch.Escribe(ruta, b)
        } catch Error as e {
            this.Pregunta("No se pudo guardar", ruta "`n`n" this.Motivo(e), [["Guardar como…", () => this.GuardaComo(t, luego)], ["Cancelar", 0]])
            return false
        }
        t.ruta := ruta, SplitPath(ruta, &n), t.nom := n, t.cod := cod, t.bin := false, t.mod := false, t.guardado := t.Rico ? "" : tx, t.S(0xB9, 0)
        this.Anota(t), this.Reciente(ruta), this.Titular(), this.Aviso("Guardado"), this.Refresca()
        if luego
            luego.Call()
        return true
    }
    static AutoGuarda() {                                   ; Guardado automático: solo archivos que ya existen, sin preguntar nada
        if this.dlg
            return
        for t in this.hojas
            if (t.mod && t.ruta != "" && !t.bin && t.fecha != "") {
                try {
                    if (FileGetTime(t.ruta, "M") != t.fecha || FileGetSize(t.ruta) != t.peso)
                        continue                            ; otro programa lo cambió: eso se pregunta aparte
                    tx := t.Origen(), b := Arch.Codifica(tx, t.cod, t.eol, &perdida)
                    if perdida
                        continue
                    this.GuardaVer(t.ruta, b, 600), Arch.Escribe(t.ruta, b)
                    t.mod := false, t.guardado := t.Rico ? "" : tx, t.S(0xB9, 0), this.Anota(t), this.Titular(), this.Refresca()
                }
            }
    }
    ; ── Versiones anteriores: antes de pisar un archivo se guarda cómo estaba ──
    static DirVer(ruta) {
        h := 0xCBF29CE484222325
        loop parse StrLower(ruta)
            h := (h ^ Ord(A_LoopField)) * 0x100000001B3
        return this.dir "\versiones\" Format("{:016X}", h)
    }
    static GuardaVer(ruta, b, cada := 0) {
        if (!this.versOn || !FileExist(ruta) || FileGetSize(ruta) > 5242880 || !FileGetSize(ruta))
            return
        try {
            v := FileRead(ruta, "RAW")
            if (v.Size = b.Size && DllCall("msvcrt\memcmp", "ptr", v, "ptr", b, "ptr", b.Size, "cdecl int") = 0)
                return
            d := this.DirVer(ruta), L := []
            loop files d "\*.ver"
                L.Push(A_LoopFileName)
            if (cada && L.Length && DateDiff(A_Now, SubStr(L[-1], 1, 14), "Seconds") < cada)
                return
            DirCreate(d), FileCopy(ruta, d "\" A_Now ".ver", 1)
            while (L.Length >= 20)                          ; quedan las 20 más nuevas
                FileDelete(d "\" L.RemoveAt(1))
        }
    }
    static MenuVersiones() {
        t := this.Doc, L := []
        loop files this.DirVer(t.ruta) "\*.ver"
            L.InsertAt(1, this.I(FormatTime(SubStr(A_LoopFileName, 1, 14), "dddd d/M/yyyy, HH:mm:ss"), Mil(A_LoopFileSize) " bytes", this.VerFn(A_LoopFileFullPath, SubStr(A_LoopFileName, 1, 14))))
        if !L.Length
            return this.Aviso("Todavía no hay versiones anteriores de este archivo")
        this.Menu("vers", this.xM[1], 76, L)
    }
    static VerFn(f, k) => () => this.AbreVersion(f, k)
    static AbreVersion(f, k) {                              ; se abre aparte, sin tocar el archivo actual
        t := this.Doc
        try q := Arch.Lee(f)
        catch Error as e
            return this.Mensaje("No se pudo abrir la versión", this.Motivo(e))
        SplitPath(t.nom, , , &ex, &n), v := Hoja(n " (" FormatTime(k, "dd-MM HH.mm") ")", t.md), v.Pon(q.t), v.cod := q.cod, v.eol := q.eol, v.mod := true, v.guardado := Chr(1)
        this.hojas.Push(v), this.VeHoja(this.hojas.Length), this.Aviso("Versión anterior: guardala con otro nombre o copiá lo que necesites")
    }
    static ExportaHtml(*) {
        t := this.Doc, this.gui.Opt("+OwnDialogs"), SplitPath(t.ruta != "" ? t.ruta : this.Propuesto(t), , &d, , &n)
        r := FileSelect("S16", (d = "" ? "" : d "\") RegExReplace(n, '[\\/:*?"<>|]') ".html", Tr("Exportar como HTML"), Tr("Página web (*.html)"))
        if (r = "")
            return
        if !RegExMatch(r, "i)\.html?$")
            r .= ".html"
        try Arch.Escribe(r, Arch.Codifica(StrReplace(Md.Html(t.Origen(), t.nom), "`n", "`r"), "UTF-8", "CRLF", &p))
        catch Error as e
            return this.Mensaje("No se pudo exportar", this.Motivo(e))
        this.Aviso("Exportado como página web")
    }
    static GuardaTodo(*) {
        for t in this.hojas
            if (t.mod && !(t.ruta = "" && t.Vacia)) {
                i := A_Index
                if (t.ruta = "")
                    this.VeHoja(i)
                if !this.Guarda(t)
                    return
            }
        this.Aviso("Todo guardado")
    }
    static Reabre(cod) {                                    ; vuelve a leer el archivo con otra codificación
        t := this.Doc
        try this.Carga(t, t.ruta, cod), t.cod := cod
        catch Error as e
            return this.Mensaje("No se pudo volver a abrir", this.Motivo(e))
        this.Titular(), this.Recuenta(), this.Refresca()
    }
    static MiraDisco() {                                    ; ¿otro programa cambió el archivo?
        t := this.Doc
        if (!t || t.ruta = "" || this.dlg || !this.activa)
            return
        if !FileExist(t.ruta) {
            if (t.fecha != "")
                t.fecha := "", t.mod := true, t.guardado := "", t.ver++, this.Titular(), this.Aviso("«" t.nom "» ya no está en el disco. Guardalo para no perderlo")
            return
        }
        try fe := FileGetTime(t.ruta, "M"), pe := FileGetSize(t.ruta)
        catch
            return
        if (fe = t.fecha && pe = t.peso)
            return
        t.fecha := fe, t.peso := pe
        if t.mod
            this.Pregunta("El archivo cambió", "Otro programa modificó «" t.nom "» y vos también tenés cambios sin guardar acá.", [["Quedarme con los míos", 0], ["Cargar del disco", () => this.Recarga(t)]])
        else
            this.Recarga(t), this.Aviso("Otro programa cambió el archivo: se volvió a cargar")
    }
    static Recarga(t) {
        q := t.Sel, f := t.S(0xCE)
        try this.Carga(t, t.ruta)
        catch Error as e
            return this.Mensaje("No se pudo volver a cargar", this.Motivo(e))
        n := t.Largo(), t.PonSel(Min(n, q[1]), Min(n, q[2]), false), t.S(0xB6, 0, f - t.S(0xCE)), this.Titular(), this.Recuenta(), this.Refresca()
    }

    ; ── Cambios en el texto ────────────────────────────────────────────
    static Cambio(t) {
        t.ver++, t.tirar := false
        ; Dibuja el texto en el acto, antes de mover el cursor: si no, al mantener una tecla las letras se
        ; dibujaban tarde y el cursor quedaba delante, en medio de una letra. Además queda fijo mientras escribís.
        if (t == this.Doc && t.h)
            DllCall("HideCaret", "ptr", t.h), DllCall("UpdateWindow", "ptr", t.h), DllCall("ShowCaret", "ptr", t.h)
        if t.Rico                                           ; qué parte del principio y del final sigue igual desde la última lectura
            q := t.Sel, t.sA := Min(t.sA, q[1]), t.sB := Min(t.sB, t.Largo() - q[2])
        if !t.mod
            t.mod := true, this.Titular(), this.Refresca()
        n := t.Largo(), d := n - t.largoP, t.largoP := n
        if (t == this.Doc && t.ruta = "" && t.Titulo())    ; el nombre de la pestaña sigue cada letra, sin esperar a que sueltes la tecla
            this.Titular(), this.Refresca()
        if (t == this.Doc && Orto.mal.Length)
            Orto.Corre(t, d)
        if (t.md && (t.sin || t.cua.Length || InStr(t.Texto, Rico.M, true)))
            SetTimer(this.fMd, -10), t.recua := true
        SetTimer(this.fOrto, -350), SetTimer(this.fCuenta, -250), this.RefrescaIds("num", "estado", "barrav")
    }
    static MOrden(w, l, m, h) {                             ; el editor avisa en el acto que cambió su texto
        if (this.Mia(h) && w >> 16 = 0x300)
            for t in this.hojas
                if (t.h = l)
                    this.Cambio(t)
    }
    static CambioSel(t) {
        if !(t == this.Doc)
            return
        if t.h                                              ; el cursor se movió: primero el texto, después el cursor
            DllCall("HideCaret", "ptr", t.h), DllCall("UpdateWindow", "ptr", t.h), DllCall("ShowCaret", "ptr", t.h)
        this.RefrescaIds("estado")
        if t.md
            SetTimer(this.fMd, -10)
        if this.orto
            SetTimer(this.fOrto, -350)
    }
    static MiraMd() {
        if ((t := this.Doc) && t.Rico)
            (t.HasOwnProp("recua") && t.recua) ? (t.recua := false, Rico.Cuadros(t), this.MiraFmt()) : this.MiraFmt()
        else if (t && t.md)
            Md.Al(t), this.RefrescaIds("num", "estado")
    }
    static esF := {b: 0, i: 0, s: 0, c: 0, l: 0, h: 0}
    static MiraFmt() {                                      ; enciende los botones según dónde está el cursor
        v := (t := this.Doc) && t.Rico ? Rico.Estado(t) : {b: 0, i: 0, s: 0, c: 0, l: 0, h: 0}, w := this.esF
        if (v.b v.i v.s v.c v.l v.h != w.b w.i w.s w.c w.l w.h)
            this.esF := v, this.RefrescaIds("f.neg", "f.cur", "f.tac", "f.cod", "f.enl", "f.tit")
    }
    static MiraOrto() => this.orto || Orto.mal.Length ? Orto.Mira() : 0
    static palabras := 0, ocultos := 0
    static Recuenta() {
        if !(t := this.Doc)
            return
        if t.Titulo()
            this.Titular(), this.Refresca()
        n := t.Largo()
        if (n < 3000000) {
            v := t.Rico && RegExMatch(t.Texto, "[" Rico.A Rico.M "]") ? Rico.Visto(t.Texto) : t.Texto, this.ocultos := n - StrLen(v)
            c := -1
            try RegExReplace(v, "[^\s]+", "", &c)
            this.palabras := c
            if (t.mod && !t.Rico && !t.bin && t.ruta != "" && StrLen(t.guardado) = n && t.fecha != "" && t.Texto == t.guardado)
                t.mod := false, this.Titular(), this.Refresca() ; se deshizo todo: ya no hay cambios
            else if (t.mod && t.ruta = "" && !n)
                t.mod := false, this.Titular(), this.Refresca()
        } else
            this.palabras := -1
        if this.buscar
            this.Cuenta()
        this.RefrescaIds("estado")
    }
    static Vigila() {                                       ; el editor se desplaza por su cuenta: la barra y los números lo siguen
        if (!this.activa || !this.H.h || !(t := this.Doc))
            return
        f := t.S(0xCE), k := t.h "|" f "|" t.S(0xBA) "|" t.Y(t.S(0xBB, f))
        if (k != this.visto)
            this.visto := k, this.RefrescaIds("num", "barrav"), this.orto ? SetTimer(this.fOrto, -200) : 0
    }
    ; reemplaza un tramo de una sola vez (un solo paso de deshacer) y deja seleccionado lo nuevo
    static Cambia(t, a, b, s, selA := "", selB := "") {
        if (t.Rico && (InStr(s, "`r") || InStr(t.Rango(a, b), "`r") || s ~= "^\s*(\|.*\||``````)")) {
            f := Rico.Cambia(t, a, b, s), t.PonSel(selA = "" ? a : selA, selB = "" ? f : selB)
            return
        }
        t.PonSel(a, b, false), t.Mete(s)
        t.PonSel(selA = "" ? a : selA, selB = "" ? a + StrLen(s) : selB)
    }
    ; líneas completas que toca la selección
    static Lineas(t, todo := false) {
        q := t.Sel
        if (todo && q[1] = q[2])
            return [0, t.Largo()]
        a := t.Inicio(q[1]), b := q[2]
        if (b > a && b > q[1] && t.Rango(b - 1, b) = "`r")  ; selección que termina justo al principio de otra línea
            b--
        return [a, t.Fin(b)]
    }
    static Transforma(fn, todo := false, *) {
        t := this.Doc, q := t.Sel
        if (t.Rico && Rico.Toca(t) && !(fn = "may" || fn = "min" || fn = "cap"))
            return this.Aviso("Esa herramienta no se puede usar adentro de una tabla")
        if (t.Rico && (fn = "may" || fn = "min" || fn = "cap")) {
            r := q[1] = q[2] ? this.Lineas(t) : q, Rico.Mapea(t, r[1], r[2], fn = "may" ? StrUpper : fn = "min" ? StrLower : (s) => StrTitle(s)), t.PonSel(q[1], q[2])
            return this.Sincro()
        }
        r := fn = "may" || fn = "min" || fn = "cap" ? (q[1] = q[2] ? this.Lineas(t) : q) : this.Lineas(t, todo)
        s := t.Rango(r[1], r[2])
        switch fn {
            case "may": n := StrUpper(s)
            case "min": n := StrLower(s)
            case "cap": n := StrTitle(s)
            case "orden": n := this.Ordena(s, false)
            case "ordenr": n := this.Ordena(s, true)
            case "rep":
                v := Map(), v.CaseSense := "On", n := "", hay := false
                for x in StrSplit(s, "`r")
                    if !v.Has(x)
                        v[x] := 1, n .= (hay ? "`r" : "") x, hay := true
            case "fin": n := RegExReplace(s, "[ \t]+(?=\r|$)")
            case "vac":
                n := "", hay := false
                for x in StrSplit(s, "`r")
                    if (Trim(x) != "")
                        n .= (hay ? "`r" : "") x, hay := true
        }
        if (n == s)
            return this.Aviso("No había nada para cambiar")
        this.Cambia(t, r[1], r[2], n, q[1] = q[2] ? Min(q[1], r[1] + StrLen(n)) : "", q[1] = q[2] ? Min(q[1], r[1] + StrLen(n)) : "")
        this.Sincro()
    }
    static Ordena(s, inv) {
        L := StrSplit(s, "`r"), fin := ""
        if (L.Length > 1 && L[-1] = "")
            L.Pop(), fin := "`r"
        x := ""
        for q in L
            x .= (A_Index = 1 ? "" : "`r") q
        return Sort(x, "D`r " (inv ? "R " : "") "CLogical") fin
    }
    static Sangra(quita) {                                  ; Tab y Mayús+Tab sobre varias líneas
        t := this.Doc, r := this.Lineas(t), s := t.Rango(r[1], r[2]), m := this.tabEsp ? Format("{:" this.tabN "}", "") : "`t"
        n := quita ? RegExReplace(s, "m`r)^(\t| {1," this.tabN "})") : RegExReplace(s, "m`r)^(?=[^\r])", m)
        if (n !== s) {
            if t.Rico
                return Rico.Sangra(t, r, s, n, m, quita)
            this.Cambia(t, r[1], r[2], n)
        }
    }
    static Duplica(*) {
        t := this.Doc, q := t.Sel, r := this.Lineas(t), s := t.Rango(r[1], r[2]), d := StrLen(s) + 1
        if (t.Rico && Rico.Toca(t))
            return this.Aviso("Esa herramienta no se puede usar adentro de una tabla")
        this.Cambia(t, r[2], r[2], "`r" s, q[1] + d, q[2] + d)
    }
    static BorraLinea(*) {
        t := this.Doc, r := this.Lineas(t), a := r[1], b := r[2]
        if (t.Rico && Rico.EnFila(t))
            return Rico.Modifica(t, "-fila")
        if (b < t.Largo())
            b++
        else if a
            a--
        this.Cambia(t, a, b, "", a, a)
    }
    static MueveLinea(d, *) {
        t := this.Doc, q := t.Sel, r := this.Lineas(t), s := t.Rango(r[1], r[2])
        if (t.Rico && Rico.Toca(t))
            return this.Aviso("Esa herramienta no se puede usar adentro de una tabla")
        if (d < 0) {
            if !r[1]
                return
            a := t.Inicio(r[1] - 1), o := t.Rango(a, r[1] - 1)
            this.Cambia(t, a, r[2], s "`r" o, q[1] - (r[1] - a), q[2] - (r[1] - a))
        } else {
            if (r[2] >= t.Largo())
                return
            b := t.Fin(r[2] + 1), o := t.Rango(r[2] + 1, b)
            this.Cambia(t, r[1], b, o "`r" s, q[1] + StrLen(o) + 1, q[2] + StrLen(o) + 1)
        }
    }
    static FechaHora(*) => this.Doc.Mete(FormatTime(, "HH:mm dd/MM/yyyy"))
    static Cmd(k, *) {
        t := this.Doc
        switch k {
            case "deshacer", "rehacer":
                if t.S(k = "deshacer" ? 0xC6 : 0x455)
                    v := t.ver, t.S(k = "deshacer" ? 0xC7 : 0x454), (v = t.ver ? this.Cambio(t) : 0), t.todo := true
            case "cortar", "copiar":
                if !t.md
                    t.S(k = "cortar" ? 0x300 : 0x301)
                else if ((q := t.Sel)[2] > q[1]) {          ; con formato: se copia el texto completo, símbolos incluidos
                    if t.Rico
                        Rico.Copia(t, q[1], q[2])
                    else
                        A_Clipboard := StrReplace(t.Rango(q[1], q[2]), "`r", "`r`n")
                    if (k = "cortar" && !(t.Rico && Rico.VaciaSel(t)))
                        t.Mete("")
                }
            case "pegar", "pegart": (t.Rico) ? Rico.Pega(t, k = "pegart") : t.S(0x440, 13)
            case "borrar": t.Mete("")
            case "todo": t.PonSel(0, -1, false)
        }
        this.Refresca()
    }
    static PonZoomT(z, *) {
        this.zoomT := Max(20, Min(500, z))
        for t in this.hojas
            t.S(0x4E1, this.zoomT, 100), Rico.Cuadros(t)
        this.visto := "", this.Refresca()
    }
    static VisteTodas() {
        for t in this.hojas
            t.Viste()
        this.visto := "", this.Refresca()
    }
    static Alterna(k, *) {
        this.%k% := !this.%k%
        if (k = "ajuste")
            for t in this.hojas
                t.PonAjuste(), t.S(0xB7)
        this.Acomoda(), this.visto := "", this.Refresca()
    }

    ; ── Buscar y reemplazar ────────────────────────────────────────────
    static AbreBusca(conReemp := false, *) {
        this.vista := "edit", this.buscar := true, this.reemp := conReemp, t := this.Doc, q := t.Sel
        if (q[2] > q[1] && q[2] - q[1] < 200 && !InStr(s := t.Rango(q[1], q[2]), "`r"))
            this.eds["busca"].Pon(this.bReg ? RegExReplace(s, "[\\.*?+\[\]{}()|^$]", "\$0") : s)
        e := this.eds["busca"], e.a := 0, e.c := StrLen(e.t), this.foco := "busca"
        this.Acomoda(), this.Cuenta(), this.Refresca()
    }
    static CierraBusca(*) {
        this.buscar := false, this.foco := "", this.Acomoda(), this.Refresca()
    }
    static Pat() {                                          ; expresión regular del usuario. En el editor el salto es `r
        s := StrReplace(StrReplace(this.eds["busca"].t, "\r\n", "\r"), "\n", "\r")
        return (this.bMay ? "" : "i") "m`r)" (this.bEnt ? "(?<!\w)(?:" s ")(?!\w)" : s)
    }
    ; próxima coincidencia desde la posición p (0 = principio). Devuelve [inicio, largo] o 0
    static Halla(t, p) => (tx := this.TextoB(t), this.HallaEn(&tx, p))
    static TextoB(t) => this.bReg || this.bMay ? t.Texto : t.Minus
    static HallaEn(&tx, p) {
        s := this.eds["busca"].t
        if (s = "")
            return 0
        if this.bReg {
            while (i := RegExMatch(tx, this.Pat(), &m, p + 1)) {
                if m.Len
                    return [i - 1, m.Len, m]
                p := i
                if (p >= StrLen(tx))
                    return 0
            }
            return 0
        }
        b := this.bMay ? s : StrLower(s), n := StrLen(b)
        while (i := InStr(tx, b, true, p + 1)) {
            if (!this.bEnt || !this.EsLetra(SubStr(tx, i + n, 1)) && (i = 1 || !this.EsLetra(SubStr(tx, i - 1, 1))))
                return [i - 1, n]
            p := i
        }
        return 0
    }
    static EsLetra(c) => c != "" && RegExMatch(Sano(c), "[\p{L}\p{N}_]")
    static HallaAtras(t, p) {                               ; la última que termina antes de p
        u := 0, i := 0
        if (!this.bReg && !this.bEnt) {
            s := this.eds["busca"].t
            if (s = "")
                return 0
            hasta := p < 0 ? 1e18 : p
            tx := SubStr(this.bMay ? t.Texto : t.Minus, 1, Min(t.Largo(), hasta))
            i := InStr(tx, this.bMay ? s : StrLower(s), true, -1)
            return i ? [i - 1, StrLen(s)] : 0
        }
        tx := this.TextoB(t)
        while (m := this.HallaEn(&tx, i)) {
            if (p >= 0 && m[1] + m[2] > p)
                break
            u := m, i := m[1] + m[2]
        }
        return u
    }
    static Busca1(d := 1, *) {                              ; siguiente (1) o anterior (-1), dando la vuelta
        if (!this.buscar && this.eds["busca"].t = "")
            return this.AbreBusca()
        t := this.Doc, q := t.Sel, vuelta := false
        try {
            if (d > 0)
                m := this.Halla(t, q[2]), (m ? 0 : (m := this.Halla(t, 0), vuelta := true))
            else
                m := this.HallaAtras(t, q[1]), (m ? 0 : (m := this.HallaAtras(t, -1), vuelta := true))
        } catch
            return this.Aviso("La expresión regular tiene un error")
        if !m
            return this.Aviso(this.eds["busca"].t = "" ? "Escribí qué buscar" : "No se encontró «" this.eds["busca"].t "»")
        t.PonSel(m[1], m[1] + m[2]), this.Centra(t)
        if vuelta
            this.Aviso(d > 0 ? "Se siguió desde el principio" : "Se siguió desde el final")
        this.Cuenta(), this.Refresca()
    }
    static Centra(t) {                                      ; deja la selección lejos de los bordes
        y := t.Y(t.Sel[1]), al := this.Zed.h * Gfx.esc, li := Max(1, this.AltoLinea(t))
        if (y > al - li * 3 || y < li)
            t.S(0xB6, 0, Round((y - al * 0.4) / li))
    }
    static AltoMin() => Round(this.tamF * this.dpi / 72 * this.zoomT / 100 * 1.15)
    static AltoLinea(t) {
        if t.md
            return Round(this.tamF * this.dpi / 72 * this.zoomT / 100 * 1.3)
        f := t.S(0xCE), n := t.S(0xBA)
        base := Round(this.tamF * this.dpi / 72 * this.zoomT / 100 * 1.25)
        ; con un Enter al final, Windows ubica el último renglón vacío a la misma altura que el de arriba: esa medida no sirve
        if (f + 1 < n && (d := Abs(t.Y(t.S(0xBB, f + 1)) - t.Y(t.S(0xBB, f)))) > base * 0.6)
            return d
        return base
    }
    static Todas(t, tope := 100000) {
        L := [], i := 0, tx := this.TextoB(t)
        while (L.Length < tope && (m := this.HallaEn(&tx, i)))
            L.Push(m), i := m[1] + m[2]
        return L
    }
    static Cuenta() {
        if (this.eds["busca"].t = "" || !(t := this.Doc))
            return this.bCuenta := ""
        if (t.Largo() > 3000000)
            return this.bCuenta := ""
        try L := this.Todas(t, 5000)
        catch
            return this.bCuenta := "Error en la expresión"
        q := t.Sel, k := 0
        for m in L
            if (m[1] = q[1] && m[1] + m[2] = q[2])
                k := A_Index
        n := L.Length
        this.bCuenta := !n ? "Sin resultados" : (k ? k " de " : "") (n >= 5000 ? "más de 5000" : n) (k ? "" : n = 1 ? " resultado" : " resultados")
    }
    static Nuevo(m) {                                       ; texto de reemplazo. Con expresión regular acepta $1, \n y \t
        s := this.eds["reemp"].t
        if !this.bReg
            return s
        s := StrReplace(StrReplace(StrReplace(StrReplace(s, "\\", Chr(1)), "\n", "`r"), "\t", "`t"), Chr(1), "\"), r := "", i := 1
        while (p := RegExMatch(s, "\$(\d|\$)", &g, i))
            r .= SubStr(s, i, p - i) (g[1] = "$" ? "$" : g[1] <= m.Count ? m[Integer(g[1])] : ""), i := p + 2
        return r SubStr(s, i)
    }
    static Reemplaza(*) {
        t := this.Doc, q := t.Sel
        try {
            m := this.Halla(t, q[1])
            if (m && m[1] = q[1] && m[1] + m[2] = q[2])
                n := this.Nuevo(m.Length > 2 ? m[3] : 0), t.Mete(n), t.PonSel(q[1] + StrLen(n))
        } catch
            return this.Aviso("La expresión regular tiene un error")
        this.Busca1(1)
    }
    static ReemplazaTodo(*) {
        t := this.Doc
        try L := this.Todas(t, 1000000)
        catch
            return this.Aviso("La expresión regular tiene un error")
        if !L.Length
            return this.Aviso("No hay nada para reemplazar")
        if t.Rico {                                         ; uno por uno, de atrás para adelante, para no perder el formato
            i := L.Length, m0 := t.S(0x445, 0, 0), t.Dibujo(false), Rico.Grupo(t, true)
            while i > 0
                m := L[i--], t.PonSel(m[1], m[1] + m[2], false), t.Mete(this.Nuevo(m.Length > 2 ? m[3] : 0))
            t.todo := true, Rico.Grupo(t, false), t.Dibujo(true), t.S(0x445, 0, m0), t.PonSel(L[1][1]), DllCall("InvalidateRect", "ptr", t.h, "ptr", 0, "int", 1), this.Cambio(t), this.Cuenta()
            return this.Aviso(L.Length = 1 ? "Se hizo 1 reemplazo" : "Se hicieron " L.Length " reemplazos")
        }
        tx := t.Texto, r := "", VarSetStrCapacity(&r, StrLen(tx) + 1024), i := 0, a := L[1][1], u := L[-1][1] + L[-1][2], i := a
        for m in L
            r .= SubStr(tx, i + 1, m[1] - i) this.Nuevo(m.Length > 2 ? m[3] : 0), i := m[1] + m[2]
        this.Cambia(t, a, u, r, a, a), this.Cuenta()
        this.Aviso(L.Length = 1 ? "Se hizo 1 reemplazo" : "Se hicieron " L.Length " reemplazos")
    }
    static IrA(*) {
        t := this.Doc, this.eds["ir"] := Ed(String(t.Saltos(t.Sel[2]) + 1)), e := this.eds["ir"], e.a := 0
        ir() {
            v := Trim(this.eds["ir"].t)
            if !IsInteger(v)
                return this.Aviso("Escribí un número de línea")
            n := Max(1, Integer(v)), t := this.Doc, tx := t.Texto
            p := n = 1 ? 0 : InStr(tx, "`r", , 1, n - 1)
            if (n > 1 && !p)
                p := t.Inicio(t.Largo())                    ; se pasó: va a la última
            t.PonSel(p), this.Centra(t)
        }
        this.Pregunta("Ir a la línea", "", [["Ir", ir], ["Cancelar", 0]], "ir")
    }

    ; ── Preguntas dentro de la ventana ─────────────────────────────────
    static Pregunta(tit, txt, bot, campo := "", campos := 0) {
        if (this.vista != "edit")
            this.vista := "edit"
        this.pop := 0, this.dlg := {tit: tit, txt: txt, bot: bot, campo: campo, campos: campos ? campos : campo = "" ? [] : [[campo, ""]], cur: 1}, this.foco := campo, this.parpadeo := true, this.Refresca()
    }
    static Mensaje(tit, txt) => this.Pregunta(tit, txt, [["Aceptar", 0]])
    static Responde(i, *) {
        if !this.dlg
            return
        f := this.dlg.bot[i][2], this.dlg := 0, this.foco := ""
        if f
            f.Call()
        this.Refresca()
    }
    static Parte(t, w, tam) {                               ; corta un texto en renglones que entren en el ancho
        L := []
        loop parse t, "`n" {
            r := ""
            for p in StrSplit(A_LoopField, " ") {
                n := r (r = "" ? "" : " ") p
                if (Gfx.MideC(n, tam) <= w) {
                    r := n
                    continue
                }
                if (r != "")
                    L.Push(r)
                while (Gfx.MideC(p, tam) > w) {              ; rutas largas sin espacios
                    k := StrLen(p)
                    while (k > 1 && Gfx.MideC(SubStr(p, 1, k), tam) > w)
                        k--
                    L.Push(SubStr(p, 1, k)), p := SubStr(p, k + 1)
                }
                r := p
            }
            L.Push(r)
        }
        return L
    }

    ; ── Extras ─────────────────────────────────────────────────────────
    static Datos(*) {
        t := this.Doc, q := t.Sel, sel := q[2] > q[1], tx := sel ? t.Rango(q[1], q[2]) : t.Texto, tx := t.Rico ? Rico.Visto(tx) : tx
        RegExReplace(tx, "\S+", "", &pa), RegExReplace(tx, "\s", "", &es), StrReplace(tx, "`r", "", , &sa), RegExReplace(tx, "(?:^|\r)[ \t]*[^\s]", "", &pf), n := StrLen(tx), mi := pa / 220
        this.Mensaje(sel ? "Estadísticas de la selección" : "Estadísticas", "Palabras: " Mil(pa) "`nCaracteres: " Mil(n) "`nCaracteres sin espacios: " Mil(n - es) "`nLíneas: " Mil(sa + 1) "`nLíneas con texto: " Mil(pf) "`nTiempo de lectura: " (mi < 1 ? "menos de 1 minuto" : Mil(Round(mi)) (Round(mi) = 1 ? " minuto" : " minutos")))
    }
    static Lee1(*) {                                        ; leer en voz alta con la voz de Windows
        if this.voz {
            try this.voz.Speak("", 3)
            this.voz := 0
            return this.Aviso("Lectura detenida")
        }
        t := this.Doc, q := t.Sel, tx := q[2] > q[1] ? t.Rango(q[1], q[2]) : t.Rango(t.Inicio(q[1]), t.Largo())
        if t.Rico
            tx := RegExReplace(Rico.Visto(tx), "[•☐☑▌─]")
        else if t.md {
            s := ""
            for l in StrSplit(tx, "`r")
                s .= Md.Pelado(l) "`n"
            tx := s
        }
        if (Trim(tx, " `t`r`n") = "")
            return this.Aviso("No hay texto para leer")
        try this.voz := ComObject("SAPI.SpVoice"), this.voz.Speak(StrReplace(tx, "`r", "`n"), 1 | 16)
        catch {
            this.voz := 0
            return this.Aviso("Windows no tiene una voz instalada")
        }
        this.Aviso("Leyendo. Elegilo de nuevo para detener"), SetTimer(this.fVoz := ObjBindMethod(this, "FinVoz"), 700)
    }
    static FinVoz() {
        try fin := !this.voz || this.voz.Status.RunningState = 1
        catch
            fin := true
        if fin
            SetTimer(this.fVoz, 0), this.voz := 0
    }
    static Concentra(*) {                                   ; F11: solo el texto
        this.conc := !this.conc
        if this.conc {
            this.buscar := false, this.vista := "edit", this.antes := this.maxi
            if !this.maxi
                this.Estado(3)
        } else if !this.antes
            this.Estado(9)
        this.Acomoda(), this.visto := "", this.Refresca()
        if this.conc
            this.Aviso("F11 o Esc para volver")
    }

    ; ── Imprimir ───────────────────────────────────────────────────────
    static Imprime(*) {
        this.pop := 0, this.Refresca()
        pd := Buffer(120, 0), NumPut("uint", 120, pd), NumPut("ptr", this.hwnd, pd, 8), NumPut("uint", 0x100 | 4 | 8 | 0x40000, pd, 40), NumPut("ushort", 1, pd, 52)
        if this.devm
            NumPut("ptr", this.Copia(this.devm), pd, 16)
        if !DllCall("comdlg32\PrintDlgW", "ptr", pd) {
            if (e := DllCall("comdlg32\CommDlgExtendedError", "uint"))
                this.Mensaje("No se pudo imprimir", e = 0x1008 ? "No hay ninguna impresora instalada." : "Windows no pudo abrir la impresora (código " e ").")
            return
        }
        dc := NumGet(pd, 32, "ptr"), di := Buffer(40, 0), NumPut("int", 40, "int", 0, "ptr", StrPtr(n := this.Doc.nom), di)
        bien := false
        if (DllCall("StartDocW", "ptr", dc, "ptr", di) > 0) {
            this.Paginas(this.Doc, dc, () => DllCall("StartPage", "ptr", dc), () => DllCall("EndPage", "ptr", dc))
            bien := DllCall("EndDoc", "ptr", dc) > 0
        }
        DllCall("DeleteDC", "ptr", dc)
        for o in [16, 24]
            if (h := NumGet(pd, o, "ptr"))
                DllCall("GlobalFree", "ptr", h)
        this.Aviso(bien ? "Enviado a la impresora" : "No se pudo imprimir")
    }
    static devm := 0
    static Copia(h) {                                       ; duplica un bloque de memoria de Windows
        n := DllCall("GlobalSize", "ptr", h, "ptr"), c := DllCall("GlobalAlloc", "uint", 2, "ptr", n, "ptr")
        DllCall("RtlMoveMemory", "ptr", DllCall("GlobalLock", "ptr", c, "ptr"), "ptr", DllCall("GlobalLock", "ptr", h, "ptr"), "ptr", n)
        DllCall("GlobalUnlock", "ptr", c), DllCall("GlobalUnlock", "ptr", h)
        return c
    }
    static ConfiguraPag(*) {
        this.pop := 0, this.Refresca(), p := Buffer(128, 0), NumPut("uint", 128, p), NumPut("ptr", this.hwnd, p, 8), NumPut("ptr", this.devm ? this.Copia(this.devm) : 0, p, 16), NumPut("uint", 2 | 8, p, 32)
        loop 4
            NumPut("int", this.margen[A_Index], p, 56 + A_Index * 4)
        if DllCall("comdlg32\PageSetupDlgW", "ptr", p) {
            loop 4
                this.margen[A_Index] := NumGet(p, 56 + A_Index * 4, "int")
            if (h := NumGet(p, 16, "ptr"))
                (this.devm) ? DllCall("GlobalFree", "ptr", this.devm) : 0, this.devm := h
            if (h := NumGet(p, 24, "ptr"))
                DllCall("GlobalFree", "ptr", h)
            this.Aviso("Página configurada")
        } else if (e := DllCall("comdlg32\CommDlgExtendedError", "uint"))
            this.Mensaje("No se pudo configurar la página", e = 0x1008 ? "No hay ninguna impresora instalada." : "Windows devolvió el código " e ".")
    }
    static Caps(dc, i) => DllCall("GetDeviceCaps", "ptr", dc, "int", i)
    static Paginas(t, dc, abre, cierra) {                   ; copia oculta en negro sobre blanco, para no gastar tinta del tema oscuro
        c := DllCall("CreateWindowExW", "uint", 0, "wstr", "RICHEDIT50W", "ptr", 0, "uint", 0x40000004, "int", 0, "int", 0, "int", 10, "int", 10, "ptr", this.hwnd, "ptr", 0, "ptr", 0, "ptr", 0, "ptr")
        S := (m, w, l) => DllCall("SendMessageW", "ptr", c, "uint", m, "ptr", w, "ptr", l, "ptr")
        S(0x459, t.md ? 2 : 1, 0), S(0x435, 0, 0x7FFFFFFE), tx := t.Texto, DllCall("SendMessageW", "ptr", c, "uint", 0x0C, "ptr", 0, "wstr", SubStr(tx, 1, 5) = "{\rtf" ? " " tx : tx)
        cf := Buffer(116, 0), NumPut("uint", 116, "uint", 0xE8000003, "uint", 0, "int", this.tamF * 20, "int", 0, "uint", 0, "uchar", 1, cf), StrPut(SubStr(this.fuente, 1, 31), cf.Ptr + 26, 32, "UTF-16")
        S(0x444, 0, cf.Ptr), S(0x444, 4, cf.Ptr)
        n := 0
        if t.md {                                           ; en papel sale con formato
            st := {cerca: false}, ls := []
            orl := StrSplit(t.Origen(), "`r"), i := 0
            while (++i <= orl.Length)
                if (!st.cerca && (fi := Rico.LeeMd(orl, i, &fin)))
                    ls.Push({tabla: fi}), i := fin
                else
                    ls.Push(Rico.Analiza(orl[i], st))
            anT := this.Caps(dc, 110) * 1440 // this.Caps(dc, 88) - Round((this.margen[1] + this.margen[3]) * 1440 / 2540)
            S(0xB1, 0, -1), Rico.Manda(c, Rico.RtfPapel(ls, Rico.Aspecto(true), anT), 2), n := 0
            p := Buffer(8, 0), S(0x43C, 0, p.Ptr)
            try {
                q := NumGet(p, "ptr"), tm := ComObjQuery(q, "{8CC497C0-A1DF-11CE-8098-00AA0047BE5D}"), ObjRelease(q)
                ComCall(24, tm, "int", 0, "int", 1, "ptr*", &rg := 0), ComCall(22, rg, "int*", &n), ObjRelease(rg), n--, tm := 0
            }
        }
        C2 := (i) => this.Caps(dc, i)
        an := C2(110) * 1440 // C2(88), al := C2(111) * 1440 // C2(90), ox := C2(112) * 1440 // C2(88), oy := C2(113) * 1440 // C2(90)   ; hoja en twips
        mg := []
        for v in this.margen                                ; centésimas de milímetro a twips. Izquierda, arriba, derecha, abajo
            mg.Push(Round(v * 1440 / 2540))
        if this.impCab
            mg[2] := Max(mg[2], 1000)
        if this.impPag
            mg[4] := Max(mg[4], 1000)
        fr := Buffer(56, 0), NumPut("ptr", dc, "ptr", dc, fr), i := 0, n := n ? n : t.Largo(), pag := 0
        lf := DllCall("CreateFontW", "int", -Round(9 * C2(90) / 72), "int", 0, "int", 0, "int", 0, "int", 400, "uint", 0, "uint", 0, "uint", 0, "uint", 1, "uint", 0, "uint", 0, "uint", 0, "uint", 0, "wstr", "Segoe UI", "ptr")
        Pie(s, y, modo) {                                   ; texto chico arriba o abajo de cada hoja
            v := DllCall("SelectObject", "ptr", dc, "ptr", lf, "ptr"), r := Buffer(16)
            NumPut("int", (mg[1] - ox) * C2(88) // 1440, "int", (y - oy) * C2(90) // 1440, "int", (an - mg[3] - ox) * C2(88) // 1440, "int", (y - oy + 300) * C2(90) // 1440, r)
            DllCall("SetTextColor", "ptr", dc, "uint", 0x606060), DllCall("SetBkMode", "ptr", dc, "int", 1), DllCall("DrawTextW", "ptr", dc, "wstr", s, "int", -1, "ptr", r, "uint", modo | 0x20 | 0x800 | 0x8000), DllCall("SelectObject", "ptr", dc, "ptr", v)
        }
        while (i < n || !pag) {
            NumPut("int", mg[1] - ox, "int", mg[2] - oy, "int", an - mg[3] - ox, "int", al - mg[4] - oy, "int", 0, "int", 0, "int", an, "int", al, "int", i, "int", -1, fr, 16)
            abre.Call(), pag++, this.impCab ? Pie(t.nom, mg[2] - 480, 0) : 0, this.impPag ? Pie(Tr("Página " pag), al - mg[4] + 180, 1) : 0
            j := S(0x439, 1, fr.Ptr), cierra.Call()
            if (j <= i)
                break
            i := j
        }
        S(0x439, 0, 0), DllCall("DestroyWindow", "ptr", c), DllCall("DeleteObject", "ptr", lf)
        return pag
    }

    ; ── Mensajes de Windows ────────────────────────────────────────────
    static Mia(h) => h = this.hwnd
    ; El dibujo en memoria no necesita un DC de pantalla. Al abrir se prepara
    ; antes de hacer visible la ventana. WM_PAINT también usa esta misma rutina.
    static Renderiza(pw, ph) {
        if (!Gfx.g || Gfx.w != pw || Gfx.h != ph || this.escUsada != Gfx.esc)
            Gfx.Lienzo(pw, ph), this.escUsada := Gfx.esc, this.sucio := "todo"
        z := this.sucio, this.sucio := "", k := Gfx.esc
        if (z != "") {
            ah := A_TickCount, this.dt := Min(40, ah - this.tPrev), this.tPrev := ah, this.animando := this.sigue := false
            if z is Array {
                for q in z
                    this.Pinta(pw / k, ph / k, [q[1], q[2], q[3] - q[1], q[4] - q[2]])
            } else
                this.Pinta(pw / k, ph / k)
            for id, v in this.anim
                if (this.sobre == id ? v < 1 : true)
                    this.animando := true
            if this.sigue
                SetTimer(this.fCuadro, -10)
            else if this.animando
                SetTimer(this.fAnima, -10)
        }
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1)
        DllCall("GdiFlush")
    }
    static MPinta(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        if (DllCall("IsIconic", "ptr", h) || !DllCall("IsWindowVisible", "ptr", h)) {
            ; Conserva la última imagen real aunque Windows informe un tamaño de ícono.
            DllCall("ValidateRect", "ptr", h, "ptr", 0)
            return 0
        }
        if this.pintando {
            DllCall("ValidateRect", "ptr", h, "ptr", 0), this.repinta := true
            return 0
        }
        this.Medida(&pw, &ph)
        if (!Gfx.g || Gfx.w != pw || Gfx.h != ph || this.escUsada != Gfx.esc)
            this.sucio := "todo"
        if (this.sucio = "todo")
            DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0)
        this.pintando := true, this.repinta := false
        ps := Buffer(80, 0), dc := DllCall("BeginPaint", "ptr", h, "ptr", ps, "ptr")
        try {
            i := A_PtrSize + 4                              ; PAINTSTRUCT.rcPaint
            x := NumGet(ps, i, "int"), y := NumGet(ps, i + 4, "int")
            an := NumGet(ps, i + 8, "int") - x, al := NumGet(ps, i + 12, "int") - y
            if (dc && pw > 0 && ph > 0 && an > 0 && al > 0) {
                this.Renderiza(pw, ph)
                ; Una transición rápida puede interrumpir hasta un hilo crítico.
                this.Medida(&actualW, &actualH)
                if (actualW != pw || actualH != ph || this.escUsada != Gfx.esc)
                    this.repinta := true
                else if !this.minimizada {
                    de := Tema.falso ? Papel.Junta(x, y, an, al) : Gfx.hdc
                    DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", an, "int", al, "ptr", de, "int", x, "int", y, "uint", 0xCC0020)
                    DllCall("GdiFlush")
                }
            }
        } finally {
            DllCall("EndPaint", "ptr", h, "ptr", ps)
            this.pintando := false
        }
        if (!this.minimizada && (this.repinta || this.sucio != ""))
            this.Refresca()
        return 0
    }
    static Medida(&w, &h) {
        r := Buffer(16, 0), DllCall("GetClientRect", "ptr", this.hwnd, "ptr", r)
        w := NumGet(r, 8, "int"), h := NumGet(r, 12, "int")
    }
    static Zed => {x: this.zx, y: this.zy, w: this.zw, h: this.zh}   ; lugar del editor
    static zx := 0, zy := 0, zw := 10, zh := 10
    static Acomoda() {                                      ; ubica el editor según lo que esté visible
        this.Medida(&pw, &ph), k := Gfx.esc, W := pw / k, H := ph / k
        this.zy := (this.conc ? 26 : 79) + (this.buscar ? (this.reemp ? 88 : 48) : 0) + 8
        if this.conc
            this.zw := Min(900, W - 80), this.zx := (W - this.zw) / 2, this.zh := H - this.zy - 40
        else
            this.zx := this.numeros ? 62 : 18, this.zw := Max(20, W - this.zx - 16), this.zh := Max(20, H - this.zy - (this.verEst ? 32 : 10))
        if (t := this.Doc)
            (t.cua.Length) ? (t.recua := true, SetTimer(this.fMd, -60)) : 0, DllCall("SetWindowPos", "ptr", t.h, "ptr", 0, "int", Round(this.zx * k), "int", Round(this.zy * k), "int", Round(this.zw * k), "int", Round(this.zh * k), "uint", 0x14)
        Tema.Margen(this.hwnd)
    }
    ; El editor es una ventana aparte y taparía los menús: mientras hay uno abierto se oculta y queda su foto
    static AcomodaYa() => (this.Acomoda(), this.Refresca())
    static Sincro() {
        if (!this.listo || !(t := this.Doc))
            return
        v := this.vista = "edit" && !this.pop && !this.dlg
        if (v && this.H.h != t.h)
            this.H := t, DllCall("ShowWindow", "ptr", t.h, "int", 4), this.visto := ""
        else if (!v && this.H.h) {
            if (this.vista = "edit")
                this.Foto(t)
            this.H := {h: 0}, DllCall("ShowWindow", "ptr", t.h, "int", 0)
        }
        if (this.activa && !DllCall("IsIconic", "ptr", this.hwnd)) {
            d := v && this.foco = "" ? t.h : this.hwnd
            if (DllCall("GetFocus", "ptr") != d)
                DllCall("SetFocus", "ptr", d)
        }
    }
    static fDc := 0, fBm := 0, fImg := 0, fW := 0, fH := 0
    static Foto(t) {
        r := Buffer(16), DllCall("GetClientRect", "ptr", t.h, "ptr", r), w := NumGet(r, 8, "int"), h := NumGet(r, 12, "int")
        if this.fDc
            DllCall("gdiplus\GdipDisposeImage", "ptr", this.fImg), DllCall("DeleteDC", "ptr", this.fDc), DllCall("DeleteObject", "ptr", this.fBm), this.fDc := 0
        if (w < 1 || h < 1)
            return
        this.fDc := Gfx.Seccion(w, h, &hb, &bits), this.fBm := hb, this.fW := w, this.fH := h
        DllCall("UpdateWindow", "ptr", t.h), dc := DllCall("GetDC", "ptr", t.h, "ptr")
        DllCall("BitBlt", "ptr", this.fDc, "int", 0, "int", 0, "int", w, "int", h, "ptr", dc, "int", 0, "int", 0, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", t.h, "ptr", dc), DllCall("GdiFlush")
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", w * 4, "int", 0x22009, "ptr", bits, "ptr*", &im := 0), this.fImg := im
    }
    static Refresca() {
        Rueda.Vence(), this.Sincro(), this.sucio := "todo", DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", 0, "int", 0)
    }
    static RefrescaIds(ids*) {                              ; redibuja solo los elementos indicados
        if (this.sucio = "todo")
            return
        z := this.sucio is Array ? this.sucio : [], k := Gfx.esc
        for id in ids {
            if !this.rects.Has(id)
                continue
            r := this.rects[id], n := [r[1] - 3, r[2] - 3, r[1] + r[3] + 3, r[2] + r[4] + 3], i := z.Length
            b := Buffer(16), NumPut("int", Floor(n[1] * k), "int", Floor(n[2] * k), "int", Ceil(n[3] * k), "int", Ceil(n[4] * k), b)
            DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", b, "int", 0)
            while i > 0 {                                   ; junta las zonas que se tocan; las lejanas van por separado
                q := z[i], u := [Min(n[1], q[1]), Min(n[2], q[2]), Max(n[3], q[3]), Max(n[4], q[4])]
                if (z.Length > 4 || (u[3] - u[1]) * (u[4] - u[2]) <= 1.25 * ((n[3] - n[1]) * (n[4] - n[2]) + (q[3] - q[1]) * (q[4] - q[2])))
                    n := u, z.RemoveAt(i), i := z.Length
                else
                    i--
            }
            z.Push(n)
        }
        if z.Length
            this.sucio := z
    }
    static Anima() => this.RefrescaIds(this.sobre, this.anim*)
    static MCalcula(w, l, m, h) {
        if !this.Mia(h)
            return
        ; En ambos formatos de WM_NCCALCSIZE el primer campo es el RECT propuesto.
        ; Windows puede dejar el marco invisible por fuera del monitor. Solo
        ; recortamos el cliente, sin mover la ventana al terminar la animación.
        if (l && DllCall("IsZoomed", "ptr", h) && !DllCall("IsIconic", "ptr", h)) {
            mon := DllCall("MonitorFromRect", "ptr", l, "uint", 2, "ptr")
            mi := Buffer(40, 0), NumPut("uint", 40, mi)
            if (mon && DllCall("GetMonitorInfoW", "ptr", mon, "ptr", mi)) {
                iz := NumGet(mi, 20, "int"), ar := NumGet(mi, 24, "int")
                de := NumGet(mi, 28, "int"), ab := NumGet(mi, 32, "int")
                if (iz = NumGet(mi, 4, "int") && ar = NumGet(mi, 8, "int") && de = NumGet(mi, 12, "int") && ab = NumGet(mi, 16, "int"))
                    ab -= 1                                 ; deja acceso a la barra oculta
                iz := Max(iz, NumGet(l, 0, "int")), ar := Max(ar, NumGet(l, 4, "int"))
                de := Min(de, NumGet(l, 8, "int")), ab := Min(ab, NumGet(l, 12, "int"))
                if (de > iz && ab > ar)
                    NumPut("int", iz, "int", ar, "int", de, "int", ab, l)
            }
        }
        return 0
    }
    static XY(l) => [(l << 48 >> 48) / Gfx.esc, (l << 32 >> 48) / Gfx.esc]
    static XYp(l) {
        b := Buffer(8), NumPut("int", l << 48 >> 48, "int", l << 32 >> 48, b)
        DllCall("ScreenToClient", "ptr", this.hwnd, "ptr", b)
        return [NumGet(b, 0, "int") / Gfx.esc, NumGet(b, 4, "int") / Gfx.esc]
    }
    static MZona(w, l, m, h) {
        if !this.Mia(h)
            return
        p := this.XYp(l), this.Medida(&pw, &ph), W1 := pw / Gfx.esc, H1 := ph / Gfx.esc
        if !DllCall("IsZoomed", "ptr", h) {
            b := 6, z := (p[2] < b ? 3 : p[2] >= H1 - b ? 6 : 0) + (p[1] < b ? 1 : p[1] >= W1 - b ? 2 : 0)
            if z
                return [10, 11, 12, 13, 14, 15, 16, 17][z]
        }
        q := this.Busca(p[1], p[2])
        if (q && q.id = "w.max")
            return 9                                        ; muestra los diseños de acople de Windows 11
        return p[2] < 42 && !q && !this.conc ? 2 : 1
    }
    static MActivaNC(w, l, m, h) {                          ; el material no se apaga al perder el foco
        if !this.Mia(h)
            return
        ; Al recuperar el foco, Windows aprovecha este aviso para dibujar su barra de título
        ; clásica encima. Se responde con la ventana "oculta" para él, así no dibuja nada.
        e := DllCall("GetWindowLongPtrW", "ptr", h, "int", -16, "ptr")
        if (e & 0x10000000)
            DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e & ~0x10000000)
        r := DllCall("DefWindowProcW", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", -1, "ptr")
        if (e & 0x10000000)
            DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e)
        return r
    }
    static MSinMarco(w, l, m, h) {
        if this.Mia(h)
            return 0
    }
    static MLimites(w, l, m, h) {                           ; tamaño mínimo, y maximizada sin tapar la barra de tareas
        if !this.Mia(h)
            return
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        q := []
        loop 8
            q.Push(NumGet(mi, A_Index * 4, "int"))          ; 1-4: monitor completo · 5-8: área de trabajo
        bt := q[8] - q[6] = q[4] - q[2] && q[7] - q[5] = q[3] - q[1]      ; barra de tareas oculta: deja 1 px para poder llamarla
        NumPut("int", q[7] - q[5], "int", q[8] - q[6] - bt, "int", q[5] - q[1], "int", q[6] - q[2], l, 8)
        NumPut("int", Min(q[7] - q[5], Round(480 * Gfx.esc)), "int", Min(q[8] - q[6], Round(400 * Gfx.esc)), l, 24)
        return 0
    }
    static MUbica(w, l, m, h) {
        if (this.Mia(h) && this.minimizada && !this.tapaVuelta && !this.abriendo
            && !(NumGet(l, 2 * A_PtrSize + 16, "uint") & 1) && NumGet(l, 2 * A_PtrSize, "int") > -30000)
            this.TaparVuelta()                               ; vuelve de minimizada: tapada hasta tener su imagen
        if (!this.Mia(h) || !Tema.falso || !Gfx.g || this.abriendo || this.minimizada)
            return
        i := 2 * A_PtrSize                                  ; WINDOWPOS.x
        if !(NumGet(l, i + 16, "uint") & 2)
            this.Adelanta(NumGet(l, i, "int"), NumGet(l, i + 4, "int"))
    }
    static MActiva(w, l, m, h) {
        if !this.Mia(h)
            return
        this.activa := (w & 0xFFFF) != 0
        if !this.activa
            this.pop := 0, SetTimer(this.fSesion, -300), SetTimer(this.fSesion, 4000)
        this.Refresca()
        if this.activa
            SetTimer(this.fPost, -1), SetTimer(this.fExt, -200)
    }
    static MFoco(w, l, m, h) {                              ; el sistema se lo pasaría solo al editor aunque haya un campo activo
        if this.Mia(h)
            return 0
    }
    static MTam(w, l, m, h) {
        if !this.Mia(h)
            return
        if (w = 1) {                                        ; SIZE_MINIMIZED
            this.minimizada := true, this.copiaCompleta := false
            return
        }
        if (w != 0 && w != 2)
            return
        transicion := this.minimizada || (this.maxi != (w = 2))
        this.minimizada := false, this.maxi := w = 2, this.pop := 0
        this.Acomoda()
        this.Refresca()
        if (transicion && !this.abriendo && !this.pintando && DllCall("IsWindowVisible", "ptr", h))
            this.PresentaYa()
        if this.tapaVuelta
            this.TerminaVuelta()
    }
    static MDpi(w, l, m, h) {
        if !this.Mia(h)
            return
        this.dpi := w & 0xFFFF, Gfx.esc := this.dpi / 96 * this.escala / 100
        DllCall("SetWindowPos", "ptr", h, "ptr", 0, "int", x := NumGet(l, 0, "int"), "int", y := NumGet(l, 4, "int"), "int", NumGet(l, 8, "int") - x, "int", NumGet(l, 12, "int") - y, "uint", 0x14)
        return 0
    }
    static MCambio(w, l, m, h) {
        if (this.Mia(h) && w = 0x14)                        ; cambió el fondo de pantalla
            Papel.clave := "", SetTimer(this.fCuadro, -1500)
        if (this.Mia(h) && (Tema.modo = "Sistema" || Tema.acento = "Sistema"))
            SetTimer(ObjBindMethod(this, "AplicaTema"), -300)
    }
    static AplicaTema() {
        Tema.Aplica(this.hwnd), this.VisteTodas()
    }
    static MCursor(w, l, m, h) {
        if (!this.Mia(h) || w != h || (l & 0xFFFF) != 1)
            return
        DllCall("SetCursor", "ptr", DllCall("LoadCursor", "ptr", 0, "ptr", this.cursorI ? 32513 : 32512, "ptr"))
        return 1
    }
    static ayudas := Map("f.tit", "Títulos", "f.lis", "Listas y citas", "f.neg", "Negrita (Ctrl+B)", "f.cur", "Cursiva (Ctrl+I)", "f.tac", "Tachado", "f.cod", "Código", "f.enl", "Enlace (Ctrl+K)", "f.tab", "Tablas", "f.lim", "Borrar formato"
        , "f.todo", "Formato", "b.lupa", "Buscar (Ctrl+F)", "b.wrap", "Ajuste de línea", "b.ajus", "Ajustes (Ctrl+,)", "b.mas", "Nueva pestaña (Ctrl+N)", "e.tipo", "Cambiar entre Markdown y texto sin formato"), gAy := 0, dcAy := 0
    static Ayuda(ver := 1) {                                ; cartelito con el nombre del botón
        if this.gAy
            this.gAy.Destroy(), this.gAy := 0
        id := this.sobre
        if (!ver || !this.ayudas.Has(id) || !this.rects.Has(id) || this.pop || this.dlg || !this.activa || this.presion != "")
            return
        P := Tema.P, k := Gfx.esc, r := this.rects[id], t := this.ayudas[id], w := Round((Gfx.Mide(t, 12.5) + 24) * k), h := Round(30 * k)
        g := this.gAy := Gui("-Caption +ToolWindow +E0x08000020 -DPIScale +Owner" this.hwnd), g.BackColor := Format("{:06X}", P.tarjeta & 0xFFFFFF), g.MarginX := g.MarginY := 0
        dc := DllCall("GetDC", "ptr", 0, "ptr"), sis := DllCall("GetDeviceCaps", "ptr", dc, "int", 90), DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        g.SetFont("s" Round(12.5 * k * 72 / sis, 1) " c" (P.oscuro ? "F2F2F2" : "1B1B1B"), "Segoe UI"), g.Add("Text", "x0 y0 w" w " h" h " Center 0x200", t)
        b := Buffer(8), NumPut("int", Round((r[1] + r[3] / 2) * k) - w // 2, "int", Round(id = "e.tipo" ? (r[2] - 38) * k : (r[2] + r[4] + 6) * k), b), DllCall("ClientToScreen", "ptr", this.hwnd, "ptr", b)
        Tema.Dwm(g.Hwnd, 33, 3), Tema.Dwm(g.Hwnd, 20, P.oscuro), g.Show("NA x" Max(0, NumGet(b, 0, "int")) " y" NumGet(b, 4, "int") " w" w " h" h)
    }
    static EsEdit(h) => this.H.h && h = this.H.h
    static Busca(x, y) {
        i := this.hits.Length
        while i > 0 {
            q := this.hits[i--]
            if (x >= q.x && x < q.x + q.w && y >= q.y && y < q.y + q.h)
                return q
        }
        return 0
    }
    static sueltos := 0
    static MMueve(w, l, m, h) {
        if !this.Mia(h) {
            if (this.sobre != "" && !this.arrastre)
                this.PonSobre(0)
            return
        }
        Critical
        p := this.XY(l), this.mx := p[1], this.my := p[2]
        ; se soltó el botón y el aviso no llegó: lo corta, pero solo si dos movimientos seguidos lo ven suelto
        ; (justo al apretar, Windows a veces todavía no lo cuenta como apretado)
        this.sueltos := this.arrastre && !Gfx.BotonAbajo() ? this.sueltos + 1 : 0
        if (this.sueltos >= 2) {
            this.arrastre := 0, this.presion := "", this.sueltos := 0, DllCall("ReleaseCapture"), this.Refresca()
            return 0
        }
        if this.sueltos                                     ; la primera vez solo espera: no mueve nada
            return 0
        if this.arrastre {
            this.arrastre.Call(p[1], p[2])
            if (this.presion = "barrav")
                this.RefrescaIds("num", "barrav")
            else if !(this.presion = "barra.ajus" && Rueda.Muestra("ajus"))
                this.Refresca()
            return 0
        }
        t := Buffer(24, 0), NumPut("uint", 24, "uint", 2, "ptr", h, t), DllCall("TrackMouseEvent", "ptr", t)
        this.PonSobre(this.Busca(p[1], p[2]))
        return 0
    }
    static PonSobre(q) {
        id := q ? q.id : "", this.cursorI := q && q.texto
        if (id != this.sobre)
            this.Ayuda(0), SetTimer(this.fAyuda, this.ayudas.Has(id) ? -600 : 0), ant := this.sobre, this.sobre := id, this.RefrescaIds(ant, id, "tab" SubStr(ant, 5), "tab" SubStr(id, 5), InStr(ant id, "rej.") ? "pop.caja" : "")
    }
    static MSale(w, l, m, h) {
        if !this.Mia(h)
            return
        if !this.arrastre
            this.PonSobre(0)
        if (m = 0x2A2)                                      ; al salir del botón, Windows repintaba el marco clásico
            return 0
    }
    ; Con la barra de título siempre puesta, cambiar el título o el ícono hace que Windows
    ; repinte su marco clásico encima de la ventana. Se hace con la ventana "oculta" para él.
    static MSinRepinte(w, l, m, h) {
        if (!this.Mia(h) || !DllCall("IsWindowVisible", "ptr", h))
            return
        e := DllCall("GetWindowLongPtrW", "ptr", h, "int", -16, "ptr")
        DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e & ~0x10000000)
        r := DllCall("DefWindowProcW", "ptr", h, "uint", m, "ptr", w, "ptr", l, "ptr")
        DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e)
        return r
    }
    static MBaja(w, l, m, h) {
        if !this.Mia(h) {
            if (this.EsEdit(h) && m = 0x201 && GetKeyState("Ctrl", "P") && this.Doc.md) {
                b := Buffer(8), NumPut("int", l << 48 >> 48, "int", l << 32 >> 48, b)
                if this.AbreEnlace(this.Doc.S(0xD7, 0, b.Ptr))
                    return 0
            }
            if (this.EsEdit(h) && m = 0x201 && this.Doc.Rico && this.Doc.cua.Length && !GetKeyState("Shift", "P") && Rico.Clic(this.Doc, l << 48 >> 48, l << 32 >> 48)) {
                this.foco := "", this.Refresca()
                return 0
            }
            if (this.EsEdit(h) && this.foco != "")          ; clic en el texto: sale del campo de búsqueda
                this.foco := "", this.Refresca()
            return
        }
        Critical
        this.Ayuda(0), p := this.XY(l), q := this.Busca(p[1], p[2])
        DllCall("SetCapture", "ptr", h)
        this.presion := q ? q.id : ""
        if (q && q.baja)
            q.baja.Call(p[1], p[2], m = 0x203), this.Refresca()
        else if q
            this.RefrescaIds(q.id)
        return 0
    }
    static MSube(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        p := this.XY(l), q := this.Busca(p[1], p[2]), id := this.presion
        this.presion := "", this.arrastre := 0
        DllCall("ReleaseCapture"), Critical("Off")
        if (q && q.id = id && q.fn && SubStr(id, 1, 3) = "dlg")
            SetTimer(q.fn, -1)                              ; fuera del mensaje del mouse: puede abrir un cuadro de Windows o cerrar el programa
        else if (q && q.id = id && q.fn)
            q.fn.Call()
        this.Refresca()
        return 0
    }
    static MSuelta(w, l, m, h) {
        if this.Mia(h)
            this.arrastre := 0, this.presion := ""
    }
    static MDer(w, l, m, h) {
        if this.EsEdit(h) {                                 ; clic derecho en el texto: lleva el cursor ahí si no hay nada seleccionado
            t := this.Doc, b := Buffer(8), NumPut("int", l << 48 >> 48, "int", l << 32 >> 48, b)
            c := t.S(0xD7, 0, b.Ptr), q := t.Sel
            if (c < q[1] || c > q[2])
                t.PonSel(c)
            return 0
        }
        if !this.Mia(h)
            return
        p := this.XY(l), q := this.Busca(p[1], p[2])
        if (q && q.der)
            q.der.Call(), this.Refresca()
        return 0
    }
    static MDerSube(w, l, m, h) {
        if !this.EsEdit(h)
            return
        this.foco := "", this.Menu("ctx", this.zx + (l << 48 >> 48) / Gfx.esc, this.zy + (l << 32 >> 48) / Gfx.esc, this.MContexto()), this.Refresca()
        return 0
    }
    static MMedio(w, l, m, h) {                             ; botón del medio sobre una pestaña: la cierra
        if (this.Mia(h) && !this.dlg && !this.pop) {
            p := this.XY(l), q := this.Busca(p[1], p[2])
            if (q && RegExMatch(q.id, "^(?:tab|tabx)(\d+)$", &g))
                this.CierraHoja(Integer(g[1])), this.Refresca()
            return 0
        }
    }
    static resto := 0
    static MRueda(w, l, m, h) {
        Critical
        d := (w << 32 >> 48) / 120, p := this.XYp(l)
        if (this.vista = "edit" && !this.pop && !this.dlg) {
            if (w & 8)
                this.PonZoomT(this.zoomT + (d > 0 ? 10 : -10))
            else if (p[2] < 42)
                this.scr["pest"] := this.scr.Get("pest", 0) - d * 80, this.Refresca()
            else if (w & 4)
                this.Doc.S(0x114, d > 0 ? 0 : 1)
            else if (t := this.Doc) {
                DllCall("SystemParametersInfoW", "uint", 0x68, "uint", 0, "uint*", &n := 3, "uint", 0)
                if (n > 100)
                    n := Max(1, t.S(0xBA) ? Floor(this.zh * Gfx.esc / Max(1, this.AltoLinea(t))) - 1 : 1)
                this.resto += -d * n, e := Integer(this.resto), this.resto -= e
                if e
                    t.S(0xB6, 0, e), this.Vigila()
            }
            return 0
        }
        k := ""
        for id, r in this.lim
            if (r.max > 0 && p[1] >= r.x && p[1] < r.x + r.w && p[2] >= r.y && p[2] < r.y + r.h && (!this.pop || id = "pop"))
                k := id
        if (k != "")
            Rueda.Gira(k, -d * 90)
        return 0
    }
    static MRuedaH(w, l, m, h) {
        if (this.H.h && !this.ajuste)
            loop Max(1, Round(Abs(w << 32 >> 48) / 40))
                this.Doc.S(0x114, (w << 32 >> 48) > 0 ? 1 : 0)
        return 0
    }
    static MNcMueve(w, l, m, h) {
        if !this.Mia(h)
            return
        t := Buffer(24, 0), NumPut("uint", 24, "uint", 0x12, "ptr", h, t), DllCall("TrackMouseEvent", "ptr", t)
        n := w = 9 ? "w.max" : ""
        if (n != this.sobre)
            ant := this.sobre, this.sobre := n, this.gMouse := 0, this.RefrescaIds(ant, n)
        if (w = 9)                                          ; si Windows lo procesa, dibuja el botón clásico encima
            return 0
    }
    static MNcBaja(w, l, m, h) {
        if !this.Mia(h)
            return
        this.pop := 0
        if (w = 9) {
            this.presion := "w.max", this.Refresca()
            return 0
        }
    }
    static MNcSube(w, l, m, h) {
        if (this.Mia(h) && w = 9) {
            this.presion := "", this.Maximiza()
            return 0
        }
    }
    static Maximiza() => this.Estado(DllCall("IsZoomed", "ptr", this.hwnd) ? 9 : 3)
    ; Conservar WS_CAPTION permite pedir las animaciones de Windows. El marco
    ; queda a cargo de MCalcula y MZona durante toda la vida de la ventana.
    static abriendo := false, minimizada := false, copiaCompleta := false
    static AlternaAnim() {
        this.animV := !this.animV
        Tema.Dwm(this.hwnd, 3, !this.animV)
    }
    ; Al volver de minimizada, Windows a veces muestra la ventana un instante antes de tener su
    ; imagen, y se ve toda blanca. Se la tapa desde que empieza a volver hasta que ya está dibujada.
    static tapaVuelta := false, fDestapa := "", fTermina := "", tVuelta := 0, planB := true
    static TaparVuelta() {
        this.tapaVuelta := true, this.Cubre(true), this.tVuelta := A_TickCount
        this.Registro("vuelve de minimizada: tapada")
        if !this.fDestapa
            this.fDestapa := ObjBindMethod(this, "Destapa", "seguridad")
        SetTimer(this.fDestapa, -700)
    }
    ; Plan A: solo se destapa cuando la copia cubrió todo el cliente en una sola región
    static TerminaVuelta(*) {
        if !this.tapaVuelta
            return
        if !this.fTermina
            this.fTermina := ObjBindMethod(this, "TerminaVuelta")
        h := this.hwnd
        if (this.pintando || DllCall("IsIconic", "ptr", h)) {
            SetTimer(this.fTermina, -15)
            return
        }
        if Tema.falso {                                     ; vidrio propio: su pintado ya es completo
            this.PresentaYa(), this.Espera("vidrio propio")
            return
        }
        this.PresentaYa()                                   ; dibuja lo que falte, sin borrar
        for c in WinGetControlsHwnd(h)                      ; el texto (RichEdit) se pinta solo: que lo haga ya
            if DllCall("IsWindowVisible", "ptr", c)
                DllCall("RedrawWindow", "ptr", c, "ptr", 0, "ptr", 0, "uint", 0x185)
        this.copiaCompleta := false
        ok := this.CopiaPrevia(h)
        falta := this.FaltaVer(h, &tipo)
        this.Medida(&pw, &ph)
        this.Registro("copia ok=" ok " region=" tipo " sin cubrir=" falta " cliente=" pw "x" ph " buffer=" Gfx.w "x" Gfx.h)
        if (ok && falta = 0)
            this.Espera("copia completa")
        else if (A_TickCount - this.tVuelta < 600)
            SetTimer(this.fTermina, -15)
        else
            this.Destapa("sin copia completa")
    }
    ; Cuántos píxeles del cliente (sin contar los controles hijos) quedan fuera de lo que se puede pintar
    static FaltaVer(h, &tipo) {
        tipo := 0, dc := DllCall("GetDC", "ptr", h, "ptr")
        if !dc
            return -1
        sis := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", 0, "int", 0, "ptr")
        r := Buffer(16, 0), DllCall("GetClientRect", "ptr", h, "ptr", r), DllCall("MapWindowPoints", "ptr", h, "ptr", 0, "ptr", r, "uint", 2)
        todo := DllCall("CreateRectRgnIndirect", "ptr", r, "ptr")
        for c in WinGetControlsHwnd(h)
            if DllCall("IsWindowVisible", "ptr", c) {
                q := Buffer(16, 0), DllCall("GetWindowRect", "ptr", c, "ptr", q)
                hr := DllCall("CreateRectRgnIndirect", "ptr", q, "ptr"), DllCall("CombineRgn", "ptr", todo, "ptr", todo, "ptr", hr, "int", 4), DllCall("DeleteObject", "ptr", hr)
            }
        falta := -1
        if (DllCall("GetRandomRgn", "ptr", dc, "ptr", sis, "int", 4) = 1) {
            dif := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", 0, "int", 0, "ptr")
            tipo := DllCall("CombineRgn", "ptr", dif, "ptr", todo, "ptr", sis, "int", 4)
            b := Buffer(16, 0), DllCall("GetRgnBox", "ptr", dif, "ptr", b)
            falta := tipo = 1 ? 0 : (NumGet(b, 8, "int") - NumGet(b, 0, "int")) * (NumGet(b, 12, "int") - NumGet(b, 4, "int"))
            DllCall("DeleteObject", "ptr", dif)
        }
        DllCall("DeleteObject", "ptr", sis), DllCall("DeleteObject", "ptr", todo), DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        return falta
    }
    static Espera(motivo) {                                 ; dos cuadros de DWM antes de mostrarla
        DllCall("GdiFlush")
        try DllCall("dwmapi\DwmFlush")
        try DllCall("dwmapi\DwmFlush")
        this.Destapa(motivo)
    }
    static Destapa(motivo := "", *) {
        if !this.tapaVuelta
            return
        this.tapaVuelta := false, this.Cubre(false)
        SetTimer(this.fDestapa, 0)
        if this.fTermina
            SetTimer(this.fTermina, 0)
        this.Registro("destapada (" motivo ") a los " (A_TickCount - this.tVuelta) " ms")
    }
    static Registro(t) {                                    ; para diagnóstico; sin uso normal
    }
    ; Plan B: el fondo de la clase de la ventana con el color del tema, en vez del blanco
    static pincel := 0
    static PonPincel() {
        if (!this.planB || !this.hwnd)
            return
        c := Tema.P.fondo & 0xFFFFFF, cr := (c & 0xFF) << 16 | c & 0xFF00 | c >> 16
        nuevo := DllCall("gdi32\CreateSolidBrush", "uint", cr, "ptr")
        DllCall("SetClassLongPtrW", "ptr", this.hwnd, "int", -10, "ptr", nuevo, "ptr")
        for c in WinGetControlsHwnd(this.hwnd)              ; el RichEdit borra con el blanco de su clase antes de pintarse oscuro
            DllCall("SetClassLongPtrW", "ptr", c, "int", -10, "ptr", nuevo, "ptr")
        if this.pincel
            DllCall("gdi32\DeleteObject", "ptr", this.pincel)
        this.pincel := nuevo
        this.Registro("pincel de fondo " Format("{:06X}", c))
    }
    static Presenta(maximizada := false) {
        h := this.hwnd, antes := A_IsCritical
        Critical
        this.abriendo := true, this.copiaCompleta := false
        try {
            Tema.Dwm(h, 3, 1), this.Cubre(true)
            this.Medida(&pw, &ph)
            if (!maximizada && pw > 0 && ph > 0 && !this.pintando) {
                this.pintando := true, this.sucio := "todo"
                try
                    this.Renderiza(pw, ph)
                finally
                    this.pintando := false
            }
            if maximizada {
                ; Conservar el rectángulo normal para restaurar. Dibujar ya al
                ; tamaño final del área de trabajo mientras sigue cubierta.
                DllCall("ShowWindow", "ptr", h, "int", 3)
                if (!DllCall("IsZoomed", "ptr", h) && !DllCall("IsIconic", "ptr", h))
                    DllCall("ShowWindow", "ptr", h, "int", 3)
            } else {
                ; SWP_SHOWWINDOW | NOZORDER | NOMOVE | NOSIZE: se activa todavía tapada,
                ; así Windows no recalcula el marco (borde blanco) después de destaparla.
                ; El primer cuadro se copia antes de entregar el foco.
                if !DllCall("SetWindowPos", "ptr", h, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x47)
                    DllCall("ShowWindow", "ptr", h, "int", 5)
            }
            this.PresentaYa()
            try DllCall("dwmapi\DwmFlush")
        } finally {
            this.abriendo := false
            this.Cubre(false), Tema.Dwm(h, 3, !this.animV)
            Critical(antes)
        }
    }
    static PresentaYa() {
        ; RDW_INVALIDATE | RDW_NOERASE | RDW_UPDATENOW | RDW_ALLCHILDREN
        DllCall("RedrawWindow", "ptr", this.hwnd, "ptr", 0, "ptr", 0, "uint", 0x1A1)
        DllCall("GdiFlush")
    }
    static MBorra(w, l, m, h) {
        if !this.Mia(h)
            return
        ; A veces WM_ERASEBKGND se adelanta a WM_WINDOWPOSCHANGED. El DC
        ; pertenece a Windows y puede cubrir solo una parte del cliente.
        if (w && (this.abriendo || this.minimizada))
            this.CopiaPrevia(h, w)
        return 1
    }
    static MPosCambiada(w, l, m, h) {
        if !this.Mia(h)
            return
        if DllCall("IsIconic", "ptr", h)
            this.minimizada := true, this.copiaCompleta := false
        else if (this.minimizada || this.abriendo)
            this.CopiaPrevia(h)
        ; Sin valor entero para que DefWindowProc envíe WM_SIZE y WM_MOVE.
    }
    static CopiaPrevia(h, prestado := 0) {
        if (this.copiaCompleta || this.pintando || !Gfx.g || Tema.falso || this.escUsada != Gfx.esc)
            return false
        if (DllCall("IsIconic", "ptr", h) || !DllCall("IsWindowVisible", "ptr", h))
            return false
        this.Medida(&pw, &ph)
        if (Gfx.w != pw || Gfx.h != ph)
            return false
        dc := prestado ? prestado : DllCall("GetDC", "ptr", h, "ptr")
        if !dc
            return false
        try {
            r := Buffer(16, 0)
            tipo := DllCall("GetClipBox", "ptr", dc, "ptr", r)
            if (tipo < 2)
                return false
            if !DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", pw, "int", ph, "ptr", Gfx.hdc, "int", 0, "int", 0, "uint", 0xCC0020)
                return false
            DllCall("GdiFlush")
            this.copiaCompleta := tipo = 2 && !NumGet(r, 0, "int64") && NumGet(r, 8, "int") = pw && NumGet(r, 12, "int") = ph
            return true
        } finally {
            if !prestado
                DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        }
    }
    static Estado(n) {                                      ; 6 minimizar · 3 maximizar · 9 restaurar
        this.pop := 0
        DllCall("ShowWindow", "ptr", this.hwnd, "int", n)
        if (n != 6)
            this.Refresca()
    }
    static MSistema(w, l, m, h) {
        if !this.Mia(h)
            return
        k := w & 0xFFF0, n := k = 0xF020 ? 6 : k = 0xF030 ? 3 : k = 0xF120 ? 9 : 0
        if n {
            this.Estado(n)
            return 0
        }
    }
    static Adelanta(x, y) {
        this.previo := "", this.Medida(&pw, &ph)
        WinGetPos(&vx, &vy, , , this.hwnd)
        if (vx = x && vy = y || !Gfx.g || Gfx.w != pw || Gfx.h != ph || this.sucio = "todo" || DllCall("IsIconic", "ptr", this.hwnd))
            return
        Papel.Junta(0, 0, pw, ph, x, y), this.previo := x "|" y
        if GetKeyState("LButton", "P")                      ; arrastrando: espera al comienzo de un cuadro, así el movimiento y el fondo salen juntos
            try DllCall("dwmapi\DwmFlush")
    }
    static MMovida(w, l, m, h) {
        if (!this.Mia(h) || !Tema.falso)
            return
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), k := this.previo, this.previo := ""
        if (k == NumGet(b, 0, "int") "|" NumGet(b, 4, "int") && Papel.lista == Papel.Llave(h)) {      ; ya lo armó Adelanta antes de moverse
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        if (Papel.Vivo() && Gfx.g && !this.pintando && this.sucio = "" && Papel.lista == Papel.Llave(h)) {
            ; vidrio en vivo: mientras se arrastra, Windows no deja correr los temporizadores ni siempre redibuja,
            ; así que en cada movimiento se copia lo de atrás y se dibuja acá mismo
            Critical
            Papel.Junta(0, 0, Gfx.w, Gfx.h, NumGet(b, 0, "int"), NumGet(b, 4, "int"))
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        if (k == NumGet(b, 0, "int") "|" NumGet(b, 4, "int") && Papel.lista == Papel.Llave(h)) {
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0), DllCall("UpdateWindow", "ptr", h)
    }
    static Late() {
        if (!this.activa || this.foco = "" || DllCall("IsIconic", "ptr", this.hwnd))
            return
        this.parpadeo := !this.parpadeo, this.RefrescaIds(this.foco)
    }

    ; ── Teclado ────────────────────────────────────────────────────────
    static MTecla(vk, l, m, h) {
        if (!this.Mia(h) && !this.EsEdit(h))
            return
        c := GetKeyState("Ctrl", "P") || GetKeyState("Ctrl"), a := GetKeyState("Alt", "P") || GetKeyState("Alt"), s := GetKeyState("Shift", "P") || GetKeyState("Shift")
        if this.Tecla(vk, c, a, s)
            return 0
    }
    ; devuelve true si la tecla ya se usó
    static Tecla(vk, c, a, s) {
        if (this.dlg || this.pop)
            return this.TeclaMenu(vk, c, a, s)
        if (c && !a) {
            f := 0
            switch vk {
                case 0x4E: f := s ? () => this.Lanza() : () => this.Nueva()                  ; N
                case 0x54: f := s ? () => this.Reabre1() : () => this.Nueva()                ; T
                case 0x4F: f := () => this.AbreDialogo()                                     ; O
                case 0x53: f := s ? () => this.GuardaComo() : () => this.Guarda()            ; S, G
                case 0x47: f := () => this.IrA()
                case 0x57, 0x73: f := s ? () => this.Cierra() : () => this.CierraHoja(this.act)                        ; W, F4
                case 0x46: f := () => this.AbreBusca(false)
                case 0x48: f := () => this.AbreBusca(true)
                case 0x50: f := () => this.Imprime()
                case 0x09: f := () => this.Salta(s ? -1 : 1)
                case 0xBB, 0x6B: f := () => this.PonZoomT(this.zoomT + 10)
                case 0xBD, 0x6D: f := () => this.PonZoomT(this.zoomT - 10)
                case 0x30, 0x60: f := () => this.PonZoomT(100)
                case 0xBC: f := () => this.Ajustes()
            }
            if (vk >= 0x31 && vk <= 0x39)
                f := () => this.VeHoja(vk = 0x39 ? this.hojas.Length : Min(this.hojas.Length, vk - 0x30))
            if f {
                SetTimer(f, -1)                             ; fuera del mensaje: puede abrir un cuadro de Windows
                return true
            }
        }
        if (c && a && vk = 0x53 && !GetKeyState("RAlt", "P")) {
            SetTimer(() => this.GuardaTodo(), -1)
            return true
        }
        if (vk = 0x7A || vk = 0x1B && this.conc) {          ; F11
            this.Concentra()
            return true
        }
        if (vk = 0x72) {                                    ; F3
            this.Busca1(s ? -1 : 1)
            return true
        }
        if (vk = 0x1B) {
            if (this.vista != "edit")
                this.vista := "edit", this.Refresca()
            else if this.buscar
                this.CierraBusca()
            return true
        }
        if (this.vista != "edit")
            return false
        if (this.foco != "")
            return this.TeclaCampo(vk, c && !a, s)
        return this.TeclaTexto(vk, c, a, s)
    }
    static TeclaTexto(vk, c, a, s) {
        if (a && !c && (vk = 0x26 || vk = 0x28))
            return (this.MueveLinea(vk = 0x26 ? -1 : 1), true)
        if (a && !c && (vk = 0x41 || vk = 0x45 || vk = 0x56 || vk = 0x48))   ; Alt + letra abre los menús
            return (this.AbreMenu(vk = 0x41 ? 1 : vk = 0x45 ? 2 : vk = 0x56 ? 3 : 4), true)
        if a
            return false
        if (vk = 0x74)
            return (this.FechaHora(), true)
        if (vk = 0x2D && s && !c)
            return (this.Cmd("pegar"), true)
        if (vk = 0x09 && !c) {
            t := this.Doc, q := t.Sel
            if (t.Rico && Rico.TabFila(t, s))
                return true
            if (s || q[2] > q[1] && InStr(t.Rango(q[1], q[2]), "`r"))
                this.Sangra(s)
            else
                t.Mete(this.tabEsp ? Format("{:" (this.tabN - Mod(q[1] - t.Inicio(q[1]), this.tabN)) "}", "") : "`t")
            return true
        }
        if (vk = 0x0D && !c) {
            Orto.Auto(this.Doc)
            if (this.Doc.md && !s && (this.Doc.Rico ? Rico.Enter(this.Doc) : Md.Enter(this.Doc)))
                return true
            t := this.Doc, q := t.Sel, i := t.Inicio(q[1])
            if (this.sangria && RegExMatch(Sano(t.Rango(i, Min(q[1], i + 400))), "^[ \t]+", &g))
                return (t.Mete("`r" g[0]), t.S(0xB7), true)
            return false
        }
        if (this.Doc.Rico && !c && (vk = 0x08 || vk = 0x2E) && Rico.Borra(this.Doc, vk = 0x2E))
            return true
        if !c
            return false
        if this.ConFmt
            switch vk {
                case 0x42: return (this.Fmt("**"), true)
                case 0x49: return (this.Fmt("*"), true)
                case 0x4B:
                    if !s
                        return (this.Fmt("enlace"), true)
                case 0x0D: return (this.Fmt("tilda"), true)
            }
        switch vk {
            case 0x43, 0x58:
                if !this.Doc.md
                    return false
                this.Cmd(vk = 0x43 ? "copiar" : "cortar")
            case 0x56: this.Cmd(s ? "pegart" : "pegar")
            case 0x41: this.Cmd("todo")
            case 0x5A: this.Cmd(s ? "rehacer" : "deshacer")
            case 0x59: this.Cmd("rehacer")
            case 0x44: this.Duplica()
            case 0x4B: s ? this.BorraLinea() : 0
            case 0x55: this.Transforma(s ? "min" : "may")
            case 0x10, 0x11, 0x12, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x28, 0x2D, 0x2E, 0x08: return false
        }
        return true                                         ; el resto cambiaría formato (centrar, interlineado): se ignora
    }
    static MLetra(w, l, m, h) {
        if !this.Mia(h) {
            if (this.EsEdit(h) && (w < 32 && w != 9 && w != 13 && w != 8 || w = 127))
                return 0
            if (this.EsEdit(h) && this.Doc.Rico && w >= 32) {
                t := this.Doc
                if (this.autoC && InStr(" .,;:!?)»`"", Chr(w)))
                    Orto.Auto(t)
                if Rico.Letra(t, Chr(w))
                    return 0
            } else if (this.EsEdit(h) && this.autoC && InStr(" .,;:!?)»`"", Chr(w)))
                Orto.Auto(this.Doc)
            return
        }
        if (this.foco = "" || w < 32 || w = 127 || !this.eds.Has(this.foco))
            return 0
        this.eds[this.foco].Mete(Chr(w)), this.CambioCampo()
        return 0
    }
    static CambioCampo() {
        this.parpadeo := true
        if (this.foco = "busca")
            this.Cuenta()
        this.Refresca()
    }
    static TeclaCampo(vk, c, s) {
        e := this.eds[this.foco], n := StrLen(e.t)
        switch vk {
            case 0x25: e.Mueve(e.a != e.c && !s ? Min(e.a, e.c) : c ? this.Palabra(e, -1) : e.c - 1, s)
            case 0x27: e.Mueve(e.a != e.c && !s ? Max(e.a, e.c) : c ? this.Palabra(e, 1) : e.c + 1, s)
            case 0x24: e.Mueve(0, s)
            case 0x23: e.Mueve(n, s)
            case 0x08, 0x2E:
                if (c && e.a = e.c)
                    e.a := this.Palabra(e, vk = 0x08 ? -1 : 1)
                vk = 0x08 ? e.Atras() : e.Supr()
                return (this.CambioCampo(), true)
            case 0x0D:
                if this.dlg
                    return (this.Responde(1), true)
                if (this.foco = "reemp")
                    this.Reemplaza()
                else
                    this.Busca1(s ? -1 : 1)
            case 0x09:
                if (this.reemp && !this.dlg) {
                    this.foco := this.foco = "busca" ? "reemp" : "busca", e := this.eds[this.foco], e.a := 0, e.c := StrLen(e.t)
                }
            default:
                if !c
                    return false
                switch vk {
                    case 0x41: e.a := 0, e.c := n
                    case 0x43, 0x58:
                        if (e.a != e.c) {
                            A_Clipboard := e.Sel
                            if (vk = 0x58)
                                e.Guarda(), e.Quita(), this.CambioCampo()
                        }
                    case 0x56:
                        x := RegExReplace(A_Clipboard, "[\r\n\t]+", " "), e.Mete(SubStr(x, 1, 2000)), this.CambioCampo()
                    case 0x5A: e.Deshace(), this.CambioCampo()
                }
        }
        this.parpadeo := true, this.Refresca()
        return true
    }
    static Palabra(e, d) {
        if (d < 0)
            return RegExMatch(Sano(SubStr(e.t, 1, e.c)), "\S+\s*$", &g) ? g.Pos - 1 : 0
        return RegExMatch(e.t, "\S+\s*", &g, e.c + 1) ? g.Pos + g.Len - 1 : StrLen(e.t)
    }
    static TeclaMenu(vk, c, a, s) {
        if (q := this.pop) {
            n := q.items.Length
            switch vk {
                case 0x1B: this.pop := 0
                case 0x26, 0x28:
                    i := q.cur, d := vk = 0x26 ? -1 : 1
                    loop n {
                        i := i = 0 && d < 0 ? n : Mod(i - 1 + d + n, n) + 1
                        if this.Vale(q.items[i])
                            break
                    }
                    q.cur := i, this.PopVe()
                case 0x25, 0x27:
                    if (SubStr(q.id, 1, 4) = "menu")
                        this.AbreMenu(Mod(SubStr(q.id, 5) - 1 + (vk = 0x25 ? 3 : 1), 4) + 1)
                case 0x0D, 0x20:
                    if (q.cur && this.Vale(q.items[q.cur]))
                        this.PopElige(q.cur)
            }
            this.Refresca()
            return true
        }
        q := this.dlg
        if (vk = 0x09 && q.campos.Length > 1) {
            for x in q.campos
                if (x[1] = q.campo) {
                    q.campo := q.campos[Mod(A_Index, q.campos.Length) + 1][1]
                    break
                }
            e := this.eds[q.campo], e.a := 0, e.c := StrLen(e.t), this.foco := q.campo, this.Refresca()
            return true
        }
        if (vk = 0x1B)
            return (this.Responde(q.bot.Length), true)      ; Esc es siempre el último botón: cancelar
        if (q.campo != "") {
            for x in q.campos                               ; se eligió otro campo con el mouse
                if (x[1] = this.foco)
                    q.campo := x[1]
            this.foco := q.campo
        }
        if (q.campo != "" && vk != 0x09 && vk != 0x0D)
            return this.TeclaCampo(vk, c && !a, s)
        switch vk {
            case 0x0D, 0x20: this.Responde(q.cur)
            case 0x09, 0x27, 0x25: q.cur := Mod(q.cur - 1 + (vk = 0x25 || vk = 0x09 && s ? q.bot.Length - 1 : 1), q.bot.Length) + 1, this.Refresca()
        }
        return !(a && !c)
    }

    ; ── Menús ──────────────────────────────────────────────────────────
    static titM := ["Archivo", "Edición", "Ver", "Herramientas"], xM := [0, 0, 0, 0]
    static AbreMenu(i, *) {
        if (this.vista != "edit")
            this.vista := "edit"
        this.foco := "", this.Menu("menu" i, this.xM[i], 76, this.%["MArchivo", "MEdicion", "MVer", "MHerram"][i]%()), this.Refresca()
    }
    static I(t, k, fn, on := 0, si := true) => {t: t, k: k, fn: fn, on: on, si: si}
    static MArchivo() {
        I := ObjBindMethod(this, "I"), t := this.Doc, L := [I("Nueva pestaña", "Ctrl+N", () => this.Nueva())]
        if this.fmtOn
            L.Push(I("Nueva pestaña de Markdown", "", () => this.Nueva(true)))
        L.Push(I("Nueva ventana", "Ctrl+Mayús+N", () => this.Lanza()), I("Reabrir la última cerrada", "Ctrl+Mayús+T", () => this.Reabre1(), 0, this.cerradas.Length > 0), I("Abrir…", "Ctrl+O", () => this.AbreDialogo())
            , I("Recientes", "›", () => this.AbreRecientes(), 0, this.recientes.Length > 0), "-"
            , I("Guardar", "Ctrl+S", () => this.Guarda()), I("Guardar como…", "Ctrl+Mayús+S", () => this.GuardaComo()), I("Guardar todo", "Ctrl+Alt+S", () => this.GuardaTodo()), I("Versiones anteriores", "›", () => this.MenuVersiones(), 0, t.ruta != "" && this.versOn))
        if t.md
            L.Push(I("Exportar como HTML…", "", () => this.ExportaHtml()))
        L.Push("-", I("Configurar página…", "", () => this.ConfiguraPag()), I("Imprimir…", "Ctrl+P", () => this.Imprime()), "-"
            , I("Cerrar pestaña", "Ctrl+W", () => this.CierraHoja(this.act)), I("Cerrar ventana", "Ctrl+Mayús+W", () => this.Cierra()), I("Salir", "", () => this.CierraTodas()))
        return L
    }
    static MEdicion() {
        I := ObjBindMethod(this, "I"), t := this.Doc, q := t.Sel, hay := q[2] > q[1]
        return [I("Deshacer", "Ctrl+Z", () => this.Cmd("deshacer"), 0, t.S(0xC6)), I("Rehacer", "Ctrl+Y", () => this.Cmd("rehacer"), 0, t.S(0x455)), "-"
            , I("Cortar", "Ctrl+X", () => this.Cmd("cortar"), 0, hay), I("Copiar", "Ctrl+C", () => this.Cmd("copiar"), 0, hay), I("Pegar", "Ctrl+V", () => this.Cmd("pegar")), I("Seleccionar todo", "Ctrl+A", () => this.Cmd("todo")), "-"
            , I("Buscar", "Ctrl+F", () => this.AbreBusca(false)), I("Buscar siguiente", "F3", () => this.Busca1(1)), I("Buscar anterior", "Mayús+F3", () => this.Busca1(-1)), I("Reemplazar", "Ctrl+H", () => this.AbreBusca(true)), I("Ir a la línea…", "Ctrl+G", () => this.IrA()), "-"
            , I("Fecha y hora", "F5", () => this.FechaHora())]
    }
    static MContexto() {
        L := this.MEdicion(), r := [], t := this.Doc
        if (Orto.mal.Length && (e := Orto.En(t.Sel[2]))) {  ; palabra marcada: primero las sugerencias
            p := t.Rango(e.a, e.a + e.n)
            for s in Orto.Sugiere(p)
                if (A_Index <= 5)
                    r.Push(this.I(s, A_Index = 1 ? "sugerencia" : "", this.CorrigeFn(t, e, s)))
            if !r.Length
                r.Push(this.Rotulo("Sin sugerencias"))
            r.Push("-", this.I("Agregar «" p "» al diccionario", "", () => Orto.Agrega(p)), this.I("Omitir por ahora", "", () => Orto.Omite(p)), "-")
        }
        for i in [1, 2, 3, 4, 5, 6, 7]
            r.Push(L[i])
        if (this.Doc.Sel[2] > this.Doc.Sel[1])
            r.Push("-", this.I("Mayúsculas", "Ctrl+U", () => this.Transforma("may")), this.I("Minúsculas", "Ctrl+Mayús+U", () => this.Transforma("min")))
        return r
    }
    static CorrigeFn(t, e, s) => () => (this.Cambia(t, e.a, e.a + e.n, s, e.a + StrLen(s), e.a + StrLen(s)), SetTimer(this.fOrto, -50))
    static MVer() {
        I := ObjBindMethod(this, "I")
        return [I("Ajuste de línea", "", () => this.Alterna("ajuste"), this.ajuste), I("Números de línea", "", () => this.Alterna("numeros"), this.numeros), I("Barra de estado", "", () => this.Alterna("verEst"), this.verEst), I("Siempre visible", "", () => this.Siempre(), this.fijada), I("Modo concentración", "F11", () => this.Concentra()), "-"
            , I("Formato Markdown", "", () => this.PasaMd(), this.Doc.md, this.fmtOn), I("Mostrar los símbolos de Markdown", "", () => this.VeSimbolos(), this.simbolos, this.Doc.md), "-"
            , I("Acercar", "Ctrl++", () => this.PonZoomT(this.zoomT + 10)), I("Alejar", "Ctrl+-", () => this.PonZoomT(this.zoomT - 10)), I("Tamaño normal", "Ctrl+0", () => this.PonZoomT(100)), "-", I("Ajustes", "Ctrl+,", () => this.Ajustes())]
    }
    static MHerram() {
        I := ObjBindMethod(this, "I"), T := (k, todo := false) => () => this.Transforma(k, todo)
        return [I("MAYÚSCULAS", "Ctrl+U", T("may")), I("minúsculas", "Ctrl+Mayús+U", T("min")), I("Cada Palabra Con Mayúscula", "", T("cap")), "-"
            , I("Duplicar línea", "Ctrl+D", () => this.Duplica()), I("Borrar línea", "Ctrl+Mayús+K", () => this.BorraLinea()), I("Subir línea", "Alt+↑", () => this.MueveLinea(-1)), I("Bajar línea", "Alt+↓", () => this.MueveLinea(1)), "-"
            , I("Ordenar líneas de la A a la Z", "", T("orden", true)), I("Ordenar líneas de la Z a la A", "", T("ordenr", true)), I("Quitar líneas repetidas", "", T("rep", true)), I("Quitar líneas vacías", "", T("vac", true)), I("Quitar espacios al final", "", T("fin", true)), "-"
            , I("Corrector ortográfico", "", () => this.PonOrto(), this.orto), I(this.voz ? "Dejar de leer" : "Leer en voz alta", "", () => this.Lee1()), I("Estadísticas…", "", () => this.Datos())]
    }
    ; ── Formato ────────────────────────────────────────────────────────
    ; la barra aparece en Markdown y en texto común; en archivos de código no
    static ConFmt => this.fmtOn && (t := this.Doc) && (t.md || t.ruta = "" || RegExMatch(t.ruta, "i)\.(txt|md|markdown)$")) ? 1 : 0
    static AbreEnlace(cp) {
        t := this.Doc
        if !t.Rico
            return Md.AbreEnlace(t, cp)
        if ((e := Rico.EnlaceEn(t, cp)) && RegExMatch(e.u, "i)^(https?://|mailto:)[^\s`"]+$")) {
            try Run(e.u)
            return true
        }
        return Md.AbreEnlace(t, cp)
    }
    static PasaMd(*) {
        t := this.Doc
        if (!t.md && t.Largo() > 300000)
            return this.Aviso("El texto es demasiado largo para darle formato")
        t.PonMd(!t.md), t.fijo := true, this.Acomoda(), this.visto := "", this.Refresca()
        this.Aviso(t.md ? "Formato Markdown activado" : "Texto sin formato: se ven los símbolos")
    }
    static VeSimbolos(*) {
        this.simbolos := !this.simbolos
        for t in this.hojas
            if t.md
                tx := t.Origen(), mo := t.mod, t.sin := this.simbolos, t.Viste(), t.Pon(tx), t.mod := mo, t.PonSel(0)
        this.Aviso(this.simbolos ? "Se ven los símbolos de Markdown" : "Vista con formato"), this.Refresca()
    }
    static PonOrto(*) {
        this.orto := !this.orto
        if (this.orto && !Orto.Init())
            this.Aviso("Windows no tiene un diccionario instalado para tu idioma")
        Orto.Mira()
    }
    static Fmt(k, v := 0, *) {
        t := this.Doc
        if !t.md {                                          ; al usar la barra, la pestaña pasa a Markdown
            if (t.Largo() > 300000)
                return this.Aviso("El texto es demasiado largo para darle formato")
            t.PonMd(true), t.fijo := true, this.Acomoda()
        }
        this.foco := "", this.Sincro()
        if t.Rico {
            if ((k = "tit" || k = "lista" || k = "cita" || k = "linea" || k = "tilda" || k = "sangra" || k = "cod" && InStr(t.Rango(t.Sel*), "`r")) && Rico.Toca(t))
                return (this.Aviso("Eso no se puede poner adentro de una tabla"), this.Refresca())
            switch k {
                case "**", "*", "~~", "cod": Rico.Alterna(t, k)
                case "tit": Rico.Titulo(t, v)
                case "lista": Rico.Lista(t, v)
                case "cita": Rico.Cita(t)
                case "sangra": this.Sangra(v)
                case "linea": Rico.Separa(t)
                case "enlace": Rico.Enlace(t)
                case "tilda": Rico.Tilda(t)
                case "tabla": Rico.Inserta(t, v[1], v[2])
                case "mtabla": Rico.Modifica(t, v)
                case "limpia": Rico.Limpia(t)
            }
            return (this.MiraFmt(), this.Refresca())
        }
        switch k {
            case "**", "*", "~~": Md.Envuelve(k)
            case "cod": Md.Codigo()
            case "tit": Md.Titulo(v)
            case "lista": Md.Lista(v)
            case "cita": Md.Cita()
            case "sangra": this.Sangra(v)
            case "linea": Md.Linea()
            case "enlace": Md.Enlace()
            case "tilda": Md.Tilda()
            case "tabla": Md.Tabla(v[1], v[2])
            case "mtabla": Md.Modifica(v)
            case "limpia": Md.Limpia()
        }
        this.Refresca()
    }
    static F(k, v := 0) => () => this.Fmt(k, v)
    static MenuTit(x) {
        l := Sano(this.Doc.Rango(i := this.Doc.Inicio(this.Doc.Sel[2]), Min(i + 8, this.Doc.Largo()))), n := this.Doc.Rico ? Rico.Estado(this.Doc).h : RegExMatch(l, "^(#{1,6})[ \t]", &g) ? g.Len[1] : 0, L := []
        for q in [["Título", 26, 46], ["Subtítulo", 22, 42], ["Encabezado", 18, 38], ["Subencabezado", 16, 35], ["Sección", 14.5, 33], ["Subsección", 13.5, 32], ["Cuerpo", 13, 32]]
            m := this.I(q[1], A_Index < 7 ? "H" A_Index : "", this.F("tit", Mod(A_Index, 7)), n = Mod(A_Index, 7)), m.tam := q[2], m.al := q[3], L.Push(m)
        this.Menu("fmt1", x, 76, L, 230)
    }
    static MenuLista(x) => this.Menu("fmt2", x, 76, [this.I("Lista con viñetas", "", this.F("lista", "vin")), this.I("Lista numerada", "", this.F("lista", "num")), this.I("Lista de tareas", "Ctrl+Enter", this.F("lista", "tarea")), "-", this.I("Aumentar sangría", "Tab", this.F("sangra", false)), this.I("Reducir sangría", "Mayús+Tab", this.F("sangra", true)), "-", this.I("Cita", "", this.F("cita")), this.I("Línea separadora", "", this.F("linea"))])
    static MenuTabla(x) {
        t := this.Doc, hay := t.Rico ? Rico.EnFila(t) : t.md ? Md.LeeTabla(t) : 0, r := {t: "", k: "", fn: 0, on: 0, si: false, rej: true, al: 212}
        this.Menu("fmt3", x, 76, [r, "-", this.I("Insertar tabla…", "", () => this.PideTabla(), 0, !hay), this.I("Modificar tabla", "›", () => this.MenuMod(x), 0, hay ? true : false)], 204)
    }
    static MenuMod(x) {
        r := this.Doc.Rico, L := []
        if r
            L.Push(this.I("Insertar fila arriba", "", this.F("mtabla", "filaa")))
        L.Push(this.I("Insertar fila abajo", "Tab al final", this.F("mtabla", "fila")))
        if r
            L.Push(this.I("Insertar columna a la izquierda", "", this.F("mtabla", "cola")))
        L.Push(this.I("Insertar columna a la derecha", "", this.F("mtabla", "col")), "-", this.I("Eliminar fila", "", this.F("mtabla", "-fila")), this.I("Eliminar columna", "", this.F("mtabla", "-col")))
        if r
            L.Push(this.I("Eliminar tabla", "", this.F("mtabla", "-tabla")))
        this.Menu("fmt3", x, 76, L)
    }
    static PideTabla() {
        this.eds["tcol"] := Ed("1"), this.eds["tfil"] := Ed("1"), e := this.eds["tcol"], e.a := 0
        pone() {
            c := Trim(this.eds["tcol"].t), f := Trim(this.eds["tfil"].t)
            if (!IsInteger(c) || !IsInteger(f) || c < 1 || f < 1)
                return this.Aviso("Escribí números de 1 en adelante")
            this.Fmt("tabla", [Min(100, Integer(f)), Min(20, Integer(c))])
        }
        this.Pregunta("Insertar tabla", "", [["Insertar", pone], ["Cancelar", 0]], "tcol", [["tcol", "Número de columnas"], ["tfil", "Cantidad de filas"]])
    }
    static MenuFmt(x) => this.Menu("fmt4", x, 76, [this.I("Títulos", "›", () => this.MenuTit(x)), this.I("Listas y citas", "›", () => this.MenuLista(x)), this.I("Tablas", "›", () => this.MenuTabla(x)), "-", this.I("Negrita", "Ctrl+B", this.F("**")), this.I("Cursiva", "Ctrl+I", this.F("*")), this.I("Tachado", "", this.F("~~")), this.I("Código", "", this.F("cod")), this.I("Enlace…", "Ctrl+K", this.F("enlace")), "-", this.I("Borrar formato", "", this.F("limpia"))])
    static PintaFmt(W, ocupa := 0) {                                    ; barra de formato, al centro
        x0 := 0
        for t in this.titM
            x0 += Gfx.Mide(t, 13) + 24
        x0 += 16, an := 366, x := Max(x0, Min((W - an) / 2, W - 134 - ocupa - an))
        if (x + an > W - 124 - ocupa) {                             ; no entra: un solo botón con todo
            if (x0 + 40 < W - 120 - ocupa)
                this.BIcono("f.todo", x0, 44, 36, 30, "letra", ObjBindMethod(this, "MenuFmt", x0))
            return
        }
        P := Tema.P
        for q in [["f.tit", "H1", 46, "MenuTit"], ["f.lis", "lista", 46, "MenuLista"], ["f.neg", "B", 34, "**"], ["f.cur", "cursiva", 34, "*"], ["f.tac", "tacha", 34, "~~"], ["f.cod", "cod", 34, "cod"], ["f.enl", "enlace", 34, "enlace"], ["f.tab", "tabla", 46, "MenuTabla"], ["f.lim", "limpia", 34, "limpia"]] {
            m := SubStr(q[4], 1, 4) = "Menu", id := q[1], w1 := q[3], v := this.esF
            on := this.Doc.Rico && (id = "f.neg" ? v.b : id = "f.cur" ? v.i : id = "f.tac" ? v.s : id = "f.cod" ? v.c : id = "f.enl" ? v.l : id = "f.tit" ? v.h : 0), col := on ? P.acento : P.texto2
            this.Fondo(id, x, 45, w1, 28, 6, this.pop && this.pop.id = "fmt" (q[4] = "MenuTit" ? 1 : q[4] = "MenuLista" ? 2 : 3) && m || on ? P.sel : 0)
            if (q[2] = "H1" || q[2] = "B")
                Gfx.Texto(id = "f.tit" && on ? "H" v.h : q[2], x + (m ? 5 : 0), 44, m ? 24 : w1, 28, 14, col, 1, "s")
            else
                Gfx.Icono(q[2], x + (m ? 8 : (w1 - 16) / 2), 51, 16, col, 1.35)
            if m
                Gfx.Icono("abajo", x + w1 - 16, 54, 11, P.texto3, 1.2)
            this.Hit(id, x, 45, w1, 28, m ? 0 : this.F(q[4]), m ? this.MenuFn(q[4], x) : 0), x += w1 + 3
        }
    }
    static MenuFn(k, x) => (*) => (this.foco := "", this.%k%(x))
    static AbreRecientes() {
        L := []
        for r in this.recientes {
            SplitPath(r, &n, &d), L.Push(this.I(n, StrLen(d) > 46 ? "…" SubStr(d, -45) : d, this.AbreFn(r)))
        }
        L.Push("-", this.I("Borrar la lista", "", () => this.recientes := []))
        this.Menu("rec", this.xM[1], 76, L)
    }
    static AbreFn(r) => () => this.Abre(r)
    static VeCarpeta() {
        try Run('explorer.exe /select,"' this.Doc.ruta '"')
    }
    static Ajustes(*) {
        this.pop := 0, this.foco := "", this.vista := "ajus", this.Refresca()
    }
    static Vale(q) => q is Object ? q.si : q != "-"
    static Alto(q) => q is Object ? (q.HasOwnProp("al") ? q.al : 32) : q != "-" ? 32 : 9
    static Menu(id, x, y, L, w := 0, cur := 0, arriba := false) {
        this.Medida(&pw, &ph), H1 := ph / Gfx.esc, W1 := pw / Gfx.esc, an := w, al := 8
        for q in L {
            al += this.Alto(q)
            if q is Object
                an := Max(an, Gfx.Mide(q.t, 13) + (q.k = "" ? 0 : Gfx.Mide(q.k, 12) + 30) + 58)
            else
                an := Max(an, Gfx.Mide(q, 14) + 58)
        }
        an := Min(an, W1 - 16), tot := al, al := Min(al, H1 - 60)
        if arriba
            y := Max(44, y - al)
        else if (y + al > H1 - 8)
            y := id = "ctx" && y - al >= 44 ? y - al : Max(44, H1 - 8 - al)
        this.scr["pop"] := 0, this.lim["pop"] := {x: 0, y: 0, w: 0, h: 0, max: Max(0, tot - al)}
        this.pop := {id: id, x: Max(8, Min(x, W1 - an - 8)), y: y, w: an, h: al, items: L, cur: cur, tot: tot}, this.PopVe()
    }
    ; listas desplegables de Ajustes
    static PopAbre(id, x, y, w, h, items, act, fn, *) {
        L := []
        for t in items
            L.Push(this.I(t, "", this.EligeFn(fn, A_Index), A_Index = act))
        this.Medida(&pw, &ph), al := items.Length * 32 + 8, H1 := ph / Gfx.esc
        this.Menu(id, x, y + h + 4 + al > H1 - 8 ? Max(44, y - al - 4) : y + h + 4, L, w, act)
    }
    static EligeFn(fn, i) => () => fn.Call(i)
    static PopVe() {                                        ; mantiene visible la opción marcada
        q := this.pop, y := 0
        if !q.cur
            return
        loop q.cur - 1
            y += this.Alto(q.items[A_Index])
        s := this.scr.Get("pop", 0)
        this.scr["pop"] := Max(0, Min(this.lim["pop"].max, y < s ? y : y + 40 > s + q.h ? y + 40 - q.h : s))
    }
    static PopElige(i) {
        f := this.pop.items[i].fn, this.pop := 0, SetTimer(() => (f.Call(), this.Refresca()), -1)
    }
    static PintaPop(W, H) {
        P := Tema.P, q := this.pop
        this.Hit("pop.fondo", 0, 0, W, H, 0, (*) => this.pop := 0, , (*) => this.pop := 0)
        this.Sombra(q.x, q.y, q.w, q.h)
        this.Hit("pop.caja", q.x, q.y, q.w, q.h)
        s := this.scr.Get("pop", 0), this.lim["pop"] := {x: q.x, y: q.y, w: q.w, h: q.h, max: Max(0, q.tot - q.h)}
        this.Clip(q.x, q.y + 1, q.w, q.h - 2), y := q.y + 4 - s
        for t in q.items {
            al := this.Alto(t)
            if (al = 9)
                Gfx.Linea(q.x + 10, y + 4.5, q.x + q.w - 10, y + 4.5, P.divisor)
            else if (t is Object && t.HasOwnProp("rej"))
                this.PintaRej(q.x + 12, y + 2)
            else if (y < q.y + q.h && y + al > q.y) {
                if t.si
                    this.Fondo("pop." A_Index, q.x + 4, y, q.w - 8, al - 1, 5, A_Index = q.cur ? P.sel : 0)
                aw := t.k = "" ? 0 : Gfx.Mide(t.k, 12)
                Gfx.Texto(t.t, q.x + 14, y, q.w - 46 - aw, al - 1, t.HasOwnProp("tam") ? t.tam : 13, t.si ? P.texto : P.texto3 & 0xFFFFFF | 0x55000000, 0, "n", true)
                if aw
                    Gfx.Texto(t.k, q.x + q.w - 14 - aw - (t.on ? 22 : 0), y, aw + 4, al - 1, 12, P.texto3)
                if t.on
                    Gfx.Icono("ok", q.x + q.w - 31, y + (al - 16) / 2, 15, P.acento, 1.6)
                if t.si
                    this.Hit("pop." A_Index, q.x + 4, y, q.w - 8, al - 1, ObjBindMethod(this, "PopElige", A_Index))
            }
            y += al
        }
        this.ClipFin(), this.Barra("pop")
    }
    static PintaRej(x, y) {                                 ; cuadrícula para elegir el tamaño de la tabla
        P := Tema.P, f := 0, c := 0
        if RegExMatch(this.sobre, "^rej\.(\d)\.(\d)$", &g)
            f := Integer(g[1]), c := Integer(g[2])
        Gfx.Texto(f ? c " x " f : "Insertar tabla", x + 2, y, 200, 24, 12.5, P.texto2)
        loop 5 {
            i := A_Index
            loop 5 {
                xx := x + (A_Index - 1) * 36, yy := y + 28 + (i - 1) * 36, on := i <= f && A_Index <= c
                Gfx.Caja(xx, yy, 31, 31, 4, on ? P.acSel : P.num), Gfx.Borde(xx, yy, 31, 31, 4, on ? P.acento : P.borde)
                this.Hit("rej." i "." A_Index, xx - 2, yy - 2, 36, 36, this.RejFn(i, A_Index))
            }
        }
    }
    static RejFn(f, c) => () => (this.pop := 0, this.Fmt("tabla", [f, c]))
    static Sombra(x, y, w, h) {
        loop 5
            Gfx.Caja(x - A_Index, y - A_Index + 3, w + A_Index * 2, h + A_Index * 2, 8 + A_Index, 0x0C000000)
        Gfx.Caja(x, y, w, h, 8, Tema.P.tarjeta), Gfx.Borde(x, y, w, h, 8, Tema.P.borde)
    }
    static PintaDlg(W, H) {
        P := Tema.P, q := this.dlg, an := Min(440, W - 40), L := q.txt = "" ? [] : this.Parte(Lengua.Lineas(q.txt), an - 48, 13.5)   ; se traduce entero y después se corta
        Gfx.Caja(0, 0, W, H, 0, P.oscuro ? 0x78000000 : 0x40000000), this.Hit("dlg.fondo", 0, 0, W, H)
        al := 128 + L.Length * 20, x := (W - an) / 2
        for c in q.campos
            al += c[2] = "" ? 46 : 70
        y := Max(20, (H - al) / 2 - 20)
        this.Sombra(x, y, an, al)
        Gfx.Texto(q.tit, x + 24, y + 18, an - 48, 30, 18, P.texto, 0, "s"), yy := y + 58
        for t in L
            Gfx.TextoC(t, x + 24, yy, an - 44, 20, 13.5, P.texto2), yy += 20
        for c in q.campos {
            if (c[2] != "")
                Gfx.Texto(c[2], x + 24, yy - 4, an - 48, 22, 13.5, P.texto2), yy += 24
            this.Campo(c[1], x + 24, yy, an - 48, 36), yy += 46
        }
        n := q.bot.Length, bw := n = 1 ? 130 : (an - 48 - (n - 1) * 8) / n, bx := n = 1 ? x + an - 154 : x + 24
        for b in q.bot {
            id := "dlg" A_Index, pr := A_Index = 1
            this.Fondo(id, bx, y + al - 54, bw, 34, 6, pr ? P.acento : P.num)
            Gfx.Borde(bx, y + al - 54, bw, 34, 6, A_Index = q.cur && q.campo = "" ? P.texto : P.borde, A_Index = q.cur && q.campo = "" ? 1.6 : 1)
            Gfx.Texto(b[1], bx, y + al - 55, bw, 34, 13.5, pr ? P.enAcento : P.texto, 1, pr ? "s" : "n")
            this.Hit(id, bx, y + al - 54, bw, 34, ObjBindMethod(this, "Responde", A_Index)), bx += bw + 8
        }
    }
    static Siempre() {
        this.fijada := !this.fijada, WinSetAlwaysOnTop(this.fijada, this.hwnd)
        this.Aviso(this.fijada ? "Siempre visible: activado" : "Siempre visible: desactivado")
    }
    static Aviso(t) {
        this.avisoT := t, SetTimer(this.fAviso, StrLen(t) > 60 ? -5500 : -3200), this.Refresca()
    }
    static FinAviso() {
        this.avisoT := "", this.Refresca()
    }
    static Hit(id, x, y, w, h, fn := 0, baja := 0, texto := false, der := 0) {
        if this.clips.Length {
            c := this.clips[-1], x2 := Min(x + w, c[1] + c[3]), y2 := Min(y + h, c[2] + c[4])
            x := Max(x, c[1]), y := Max(y, c[2]), w := x2 - x, h := y2 - y
            if (w <= 0 || h <= 0)
                return
        }
        this.hitsN.Push({id: id, x: x, y: y, w: w, h: h, fn: fn, baja: baja, texto: texto, der: der})
    }
    static Clip(x, y, w, h) {
        if this.clips.Length {
            c := this.clips[-1], x2 := Min(x + w, c[1] + c[3]), y2 := Min(y + h, c[2] + c[4])
            x := Max(x, c[1]), y := Max(y, c[2]), w := Max(0, x2 - x), h := Max(0, y2 - y)
        }
        this.clips.Push([x, y, w, h]), Gfx.Recorte(x, y, w, h)
    }
    static ClipFin() {
        if this.clips.Length
            this.clips.Pop()
        if this.clips.Length
            Gfx.Recorte(this.clips[-1]*)
        else
            Gfx.SinRecorte()
    }
    static Brillo(id) {                                     ; 0..1, transición suave al pasar el mouse
        obj := this.sobre == id, v := this.anim.Get(id, 0)
        if (obj && v < 1)
            v := Min(1, v + (this.animV ? this.dt / 90 : 1)), this.animando := true
        else if (!obj && v > 0)
            v := Max(0, v - (this.animV ? this.dt / 160 : 1)), this.animando := true
        if v
            this.anim[id] := v
        else if this.anim.Has(id)
            this.anim.Delete(id)
        return v
    }
    static Fondo(id, x, y, w, h, r, base := 0) {
        P := Tema.P
        if Gfx.Fuera(x, y, w, h)
            return
        if base
            Gfx.Caja(x, y, w, h, r, base)
        if (this.presion == id && this.sobre == id)
            Gfx.Caja(x, y, w, h, r, P.aprieta)
        else if (v := this.Brillo(id))
            Gfx.Caja(x, y, w, h, r, (Round((P.sobre >> 24) * v) << 24) | (P.sobre & 0xFFFFFF))
    }
    static BIcono(id, x, y, w, h, ic, fn, on := false, tam := 16, r := 6) {
        this.Fondo(id, x, y, w, h, r, on ? Tema.P.sel : 0)
        Gfx.Icono(ic, x + (w - tam) / 2, y + (h - tam) / 2, tam, on ? Tema.P.acento : Tema.P.texto2, 1.35)
        this.Hit(id, x, y, w, h, fn)
    }
    static Campo(id, x, y, w, h, mono := false, mal := false) {
        P := Tema.P, e := this.eds[id], f := this.foco = id
        this.Fondo(id, x, y, w, h, 6, P.campo)
        Gfx.Borde(x, y, w, h, 6, mal ? P.peligro : f ? P.acento : P.borde, f || mal ? 1.4 : 1)
        this.Hit(id, x, y, w, h, 0, ObjBindMethod(this, "CampoBaja", id), true)
        e.Dibuja(x + 11, y, w - 22, h, 15, mono ? "m" : "n", P.texto, false, f)
    }
    static CampoBaja(id, x, y, doble) {
        e := this.eds[id], this.foco := id, this.parpadeo := true
        this.TomaTexto(e, x, doble)
    }
    static TomaTexto(e, x, doble) {
        if doble
            e.a := 0, e.c := StrLen(e.t)
        else
            e.c := e.a := e.PosDe(x), this.arrastre := (mx, my) => e.c := e.PosDe(mx)
    }
    static Combo(id, x, y, w, h, items, act, fn) {          ; lista desplegable
        P := Tema.P, ab := this.pop && this.pop.id = id
        this.Fondo(id, x, y, w, h, 6, P.num), Gfx.Borde(x, y, w, h, 6, ab ? P.texto3 : P.borde)
        Gfx.Texto(act ? items[act] : "", x + 11, y, w - 38, h, 14, P.texto, 0, "n", true)
        Gfx.Icono("combo", x + w - 27, y + (h - 15) / 2, 15, P.texto2, 1.3)
        this.Hit(id, x, y, w, h, 0, ObjBindMethod(this, "PopAbre", id, x, y, w, h, items, act, fn))
    }
    static Barra(k) {                                       ; barra de desplazamiento fina
        r := this.lim[k]
        if (r.max <= 0)
            return
        al := Max(24, r.h * r.h / (r.h + r.max)), y := r.y + 3 + (r.h - 6 - al) * this.scr.Get(k, 0) / r.max
        id := "barra." k, an := this.presion = id || this.sobre = id ? 6 : 3
        Gfx.Caja(r.x + r.w - 4 - an, y, an, al, an / 2, Tema.P.texto3)
        this.Hit(id, r.x + r.w - 14, r.y, 14, r.h, 0, ObjBindMethod(this, "BarraBaja", k, al))
    }
    static BarraBaja(k, al, x, y, doble) {                  ; arrastrar la barra con el mouse
        r := this.lim[k], util := r.h - 6 - al, y0 := r.y + 3 + util * this.scr.Get(k, 0) / r.max
        d := y >= y0 && y <= y0 + al ? y - y0 : al / 2
        mv(mx, my) {
            this.scr[k] := Max(0, Min(r.max, (my - d - r.y - 3) / Max(1, util) * r.max))
        }
        mv(x, y), this.arrastre := mv
    }
    static AbreZona(k, x, y, w, h) {
        this.zona := {x: x, y: y, w: w, h: h}, this.Clip(x, y, w, h)
        mx := this.limV.Has(k) ? this.limV[k].max : 0
        this.scr[k] := Max(0, Min(this.scr.Get(k, 0), mx))
        return y - this.scr[k] + 0.002                      ; así lo que cae justo entre dos píxeles redondea siempre para el mismo lado
    }
    static CierraZona(k, yFin) {
        z := this.zona, tot := Round(yFin - (z.y - this.scr[k]) - 0.002, 3)
        this.ClipFin()
        this.lim[k] := {x: z.x, y: z.y, w: z.w, h: z.h, max: Max(0, tot - z.h), s0: this.scr[k]}
        this.Barra(k)
        if (this.scr[k] > this.lim[k].max)
            this.sigue := true
    }
    static Titulo(t, sub, x, y) {
        Gfx.Texto(t, x, y + 16, 500, 32, 22, Tema.P.texto, 0, "s")
        Gfx.Texto(sub, x, y + 48, 900, 20, 13, Tema.P.texto3)
        return y + 78
    }
    static Ind(L, v, no := 1) {
        for q in L
            if (q = v)
                return A_Index
        return no
    }
    static Llave(id, x, y, on, fn) {
        P := Tema.P
        this.Fondo(id, x, y, 42, 22, 11, on ? P.acento : P.campo)
        if !on
            Gfx.Borde(x, y, 42, 22, 11, P.texto3)
        Gfx.Punto(x + (on ? 31 : 11), y + 11, on ? 7 : 6, on ? P.enAcento : P.texto2)
        this.Hit(id, x - 4, y - 6, 50, 34, fn)
    }
    static PonMotor(i, *) {
        Tema.motor := this.origenes[i], Tema.falla := false, Papel.clave := "", this.AplicaTema()
    }
    static PonTema(k, L, i) {
        Tema.%k% := L[i], this.AplicaTema()
    }
    static PonLetra(i) {
        Gfx.letra := i = 2 ? "Suave" : "Nítido", this.Refresca()
    }
    static PonZoom(i) {
        this.escala := this.zooms[i], Gfx.esc := this.dpi / 96 * this.escala / 100, this.Acomoda(), this.VisteTodas()
        if DllCall("IsZoomed", "ptr", this.hwnd)            ; maximizada: conserva su tamaño
            return
        r := Buffer(16), DllCall("GetWindowRect", "ptr", this.hwnd, "ptr", r), mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", this.hwnd, "uint", 2, "ptr"), "ptr", mi)
        a := []
        loop 4
            a.Push(NumGet(mi, 16 + A_Index * 4, "int"))
        x := NumGet(r, 0, "int"), y := NumGet(r, 4, "int"), an := NumGet(r, 8, "int") - x, al := NumGet(r, 12, "int") - y
        w := Max(an, Min(a[3] - a[1], Round(480 * Gfx.esc))), h := Max(al, Min(a[4] - a[2], Round(400 * Gfx.esc)))
        if (w != an || h != al)                             ; solo crece si quedó más chica que el mínimo
            DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", 0, "int", Max(a[1], Min(x, a[3] - w)), "int", Max(a[2], Min(y, a[4] - h)), "int", w, "int", h, "uint", 0x14)
    }
    static PonAc(n) {
        Tema.acento := n, this.AplicaTema()
    }

    ; ── Dibujo de la ventana ───────────────────────────────────────────
    static Pinta(W, H, zona := 0) {
        P := Tema.P, this.hitsN := [], this.clips := [], this.limV := this.lim
        if !zona
            this.lim := Map()
        Gfx.Zona(zona)
        if zona
            this.Clip(zona*)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", Gfx.g, "int", Gfx.Suavizado())
        Gfx.Limpia(Tema.opaco ? (P.fondo | 0xFF000000) : P.fondo)
        vidrio := Tema.material = "HyperGlass" && !Tema.opaco
        if vidrio
            Gfx.Degrade(0, 0, W, 130, 0, P.oscuro ? 0x20FFFFFF : 0x50FFFFFF, 0x00FFFFFF)
        if this.conc {
            Gfx.Limpia(P.hoja | 0xFF000000), this.BarraV(W)
            if (this.fDc && !this.H.h && Abs(this.fW - this.zw * Gfx.esc) < 2)
                this.PintaFoto()
            if (this.avisoT != "")
                Gfx.Texto(this.avisoT, 0, H - 34, W, 26, 12.5, P.texto3, 1)
            if this.dlg
                this.PintaDlg(W, H)
            if this.pop
                this.PintaPop(W, H)
            return this.FinPinta(zona)
        }
        if (!zona || zona[2] < 43)
            this.Pestanas(W)
        for q in [["w.cerrar", "cerrar", () => this.Cierra()], ["w.max", DllCall("IsZoomed", "ptr", this.hwnd) ? "rest" : "maxi", 0], ["w.min", "min", () => this.Estado(6)]] {
            x := W - 44 * A_Index
            if (A_Index = 1) {
                if (v := this.Brillo(q[1]))
                    Gfx.Caja(x, 0, 60, 34, 0, (Round(v * 255) << 24) | 0xC42B1C)
                c := v > 0.5 ? 0xFFFFFFFF : P.texto
            } else
                this.Fondo(q[1], x, 0, 44, 34, 0), c := P.texto
            Gfx.Icono(q[2], x + 15, 10, 14, c, 1.1), this.Hit(q[1], x, 0, 44, 34, q[3])
        }
        ; menús
        x := 8
        for t in this.titM {
            an := Gfx.Mide(t, 13) + 22, this.xM[A_Index] := x, id := "m" A_Index
            this.Fondo(id, x, 45, an, 28, 6, this.pop && this.pop.id = "menu" A_Index ? P.sel : 0)
            Gfx.Texto(t, x, 44, an, 28, 13, P.texto2, 1), this.Hit(id, x, 45, an, 28, 0, ObjBindMethod(this, "AbreMenu", A_Index)), x += an + 2
        }
        this.BIcono("b.ajus", W - 42, 44, 32, 30, "ajus", () => this.vista = "ajus" ? this.vista := "edit" : this.Ajustes(), this.vista = "ajus")
        if (Actualiza.est = "hay")
            Gfx.Punto(W - 16, 50, 4, P.acento)
        this.BIcono("b.wrap", W - 78, 44, 32, 30, "ajuste", () => this.Alterna("ajuste"), this.ajuste)
        this.BIcono("b.lupa", W - 114, 44, 32, 30, "lupa", () => this.buscar && this.vista = "edit" ? this.CierraBusca() : this.AbreBusca(false), this.buscar)

        ocupa := Actualiza.Arriba(W - 124, 46, W < 860)
        if (this.ConFmt && this.vista = "edit")
            this.PintaFmt(W, ocupa)

        ; hoja
        y0 := 78, liso := this.vista = "edit"
        Gfx.Caja(0, y0, W, H - y0 + 20, 0, liso ? P.hoja : P.panel), Gfx.Linea(0, y0 + 0.5, W, y0 + 0.5, P.borde)
        if liso {
            if this.buscar
                this.PintaBusca(W)
            if (this.fDc && !this.H.h && Abs(this.fW - this.zw * Gfx.esc) < 2)
                this.PintaFoto()
            if this.numeros
                this.PintaNum()
            this.BarraV(W)
            if this.verEst
                this.PintaEstado(W, H)
        } else
            this.VAjus(0, y0 + 1, W, H - y0 - 1)

        if this.maxi {
        } else if vidrio
            Gfx.Borde(0, 0, W, H, 8, P.oscuro ? 0x38FFFFFF : 0x90FFFFFF, 1.2)
        else if !Tema.opaco
            Gfx.Borde(0, 0, W, H, 8, P.borde)
        if this.dlg
            this.PintaDlg(W, H)
        if this.pop
            this.PintaPop(W, H)
        this.FinPinta(zona)
    }
    static FinPinta(zona) {
        if zona
            this.ClipFin(), Gfx.Zona()
        else {
            this.hits := this.hitsN, this.rects := Map()
            for q in this.hits
                this.rects[q.id] := [q.x, q.y, q.w, q.h]
            viejos := []
            for id in this.anim
                if !this.rects.Has(id)
                    viejos.Push(id)
            for id in viejos
                this.anim.Delete(id)
        }
    }
    static PintaFoto() {                                    ; a tamaño exacto, sin suavizar
        k := Gfx.esc, DllCall("gdiplus\GdipSaveGraphics", "ptr", Gfx.g, "uint*", &e := 0), DllCall("gdiplus\GdipResetWorldTransform", "ptr", Gfx.g)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", Gfx.g, "int", 5), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", Gfx.g, "int", 3)
        DllCall("gdiplus\GdipDrawImageRectI", "ptr", Gfx.g, "ptr", this.fImg, "int", Round(this.zx * k), "int", Round(this.zy * k), "int", this.fW, "int", this.fH)
        DllCall("gdiplus\GdipRestoreGraphics", "ptr", Gfx.g, "uint", e)
    }
    static verPest := true
    static Pestanas(W) {
        P := Tema.P, n := this.hojas.Length, x0 := 8, dis := W - 132 - 54 - x0
        an := Max(110, Min(210, dis / Max(1, n))), mx := Max(0, an * n - dis), s := this.scr.Get("pest", 0)
        if this.verPest
            i := this.act - 1, s := i * an < s ? i * an : (i + 1) * an - dis > s ? (i + 1) * an - dis : s, this.verPest := false
        this.scr["pest"] := s := Max(0, Min(mx, s))
        this.Clip(x0, 0, dis, 42)
        for t in this.hojas {
            x := x0 + (A_Index - 1) * an - s, ac := A_Index = this.act && this.vista = "edit", id := "tab" A_Index, idx := "tabx" A_Index
            if (x + an < x0 || x > x0 + dis)
                continue
            this.Fondo(id, x, 6, an - 4, 31, 7, ac ? P.sel : 0)
            if ac
                Gfx.Caja(x + 9, 34.5, an - 22, 2, 1, P.acento)
            Gfx.Icono("hoja", x + 9, 14, 15, ac ? P.acento : P.texto3, 1.2)
            Gfx.Texto(t.tit, x + 30, 6, an - 62, 30, 13, ac ? P.texto : P.texto2, 0, "n", true)
            this.Hit(id, x, 6, an - 4, 31, 0, ObjBindMethod(this, "TabBaja", A_Index, an, x0), , ObjBindMethod(this, "TabMenu", A_Index))
            enc := this.sobre == id || this.sobre == idx, cx := x + an - 31
            this.Fondo(idx, cx, 10, 23, 23, 5)
            if (t.mod && !enc)
                Gfx.Punto(cx + 11.5, 21.5, 3.6, P.texto2)
            else if (ac || enc)
                Gfx.Icono("cerrar", cx + 6, 16, 11, P.texto2, 1.1)
            this.Hit(idx, cx, 10, 23, 23, ObjBindMethod(this, "CierraHoja", A_Index))
        }
        this.ClipFin()
        this.BIcono("b.mas", x0 + Min(dis, an * n) + 3, 7, 30, 29, "mas", () => this.Nueva(), false, 14)
    }
    static TabBaja(i, an, x0, x, y, doble) {
        if (i != this.act || this.vista != "edit")
            this.VeHoja(i)
        xi := x
        mv(mx, my) {                                        ; arrastrar para cambiar el orden
            if (Abs(mx - xi) < 12)
                return
            d := Max(1, Min(this.hojas.Length, Floor((mx - x0 + this.scr.Get("pest", 0)) / an) + 1))
            if (d != this.act)
                t := this.hojas.RemoveAt(this.act), this.hojas.InsertAt(d, t), this.act := d, xi := mx
        }
        this.arrastre := mv
    }
    static TabMenu(i) {
        this.VeHoja(i), t := this.Doc
        this.Menu("tabm", this.mx, 40, [this.I("Guardar", "Ctrl+S", () => this.Guarda()), this.I("Cerrar", "Ctrl+W", () => this.CierraHoja(this.act)), this.I("Cerrar las demás", "", () => this.CierraOtras(), 0, this.hojas.Length > 1), "-"
            , this.I("Copiar la ruta", "", () => (A_Clipboard := t.ruta, this.Aviso("Ruta copiada")), 0, t.ruta != ""), this.I("Abrir la carpeta", "", () => this.VeCarpeta(), 0, t.ruta != "")])
    }
    static PintaBusca(W) {
        P := Tema.P, y := 86, cw := Min(360, Max(150, W - 420)), x := 16
        this.Campo("busca", x, y, cw, 32), x += cw + 6
        if (this.eds["busca"].t = "" && this.foco != "busca")
            Gfx.Texto("Buscar", 28, y, 100, 32, 14, P.texto3)
        for q in [["bMay", "Aa", "Distinguir mayúsculas"], ["bEnt", "ab|", "Palabra completa"], ["bReg", ".*", "Expresión regular"]] {
            k := q[1], on := this.%k%
            this.Fondo(k, x, y + 1, 32, 30, 6, on ? P.acento2 : 0), Gfx.Texto(q[2], x, y, 32, 30, 13, on ? P.acento : P.texto2, 1, "s")
            this.Hit(k, x, y + 1, 32, 30, ObjBindMethod(this, "Opcion", k, q[3])), x += 34
        }
        this.BIcono("b.ant", x + 4, y + 1, 30, 30, "arriba", () => this.Busca1(-1)), this.BIcono("b.sig", x + 36, y + 1, 30, 30, "abajo", () => this.Busca1(1)), x += 74
        Gfx.Texto(this.bCuenta, x, y, W - x - 48, 32, 12.5, this.bCuenta = "Sin resultados" || InStr(this.bCuenta, "Error") ? P.peligro : P.texto3, 0, "n", true)
        this.BIcono("b.cb", W - 44, y + 1, 30, 30, "cerrar", () => this.CierraBusca(), false, 12)
        if this.reemp {
            y += 40, this.Campo("reemp", 16, y, cw, 32), x := 16 + cw + 6
            if (this.eds["reemp"].t = "" && this.foco != "reemp")
                Gfx.Texto("Reemplazar por", 28, y, 150, 32, 14, P.texto3)
            for q in [["Reemplazar", "Reemplaza"], ["Reemplazar todo", "ReemplazaTodo"]] {
                an := Gfx.Mide(q[1], 13) + 24, id := "br" A_Index
                this.Fondo(id, x, y, an, 32, 6, P.num), Gfx.Borde(x, y, an, 32, 6, P.borde), Gfx.Texto(q[1], x, y - 1, an, 32, 13, P.texto, 1)
                this.Hit(id, x, y, an, 32, ObjBindMethod(this, q[2])), x += an + 6
            }
        }
        yl := this.zy - 8
        Gfx.Linea(0, yl + 0.5, W, yl + 0.5, P.divisor)
    }
    static Opcion(k, nom) {
        this.%k% := !this.%k%, this.Cuenta(), this.Aviso(nom ": " (this.%k% ? "activado" : "desactivado"))
    }
    static PintaNum() {                                     ; números al lado de cada línea verdadera (no de cada renglón cortado)
        P := Tema.P, t := this.Doc, k := Gfx.esc, this.Hit("num", 0, this.zy - 2, this.zx - 8, this.zh + 4, , , true)
        if Gfx.Fuera(0, this.zy, this.zx, this.zh)
            return
        this.Clip(0, this.zy - 1, this.zx - 6, this.zh + 1)
        i := Max(0, t.S(0xCE) - 2), n := t.S(0xBA), al := this.AltoLinea(t) / k,     ; desde un poco antes: el editor a veces dice mal cuál es la primera línea a la vista
        act := t.Inicio(t.Sel[2]), num := 0, tam := Max(8, Min(20, this.tamF * 96 / 72 * this.zoomT / 100 * 0.86))
        yAnt := ""
        while (i < n) {
            c := t.S(0xBB, i), y := t.Y(c) / k
            ; el último renglón vacío (después de un Enter al final) Windows lo ubica a la altura del de arriba:
            ; cada renglón va al menos uno más abajo que el anterior
            if (yAnt != "" && y < yAnt + al / 2)
                y := yAnt + al
            yAnt := y
            if (c < 0 || y > this.zh)
                break
            if (y <= -al) {                                 ; queda arriba, fuera de la vista
                if (!c || t.Rango(c - 1, c) = "`r")
                    num := num ? num + 1 : t.Saltos(c) + 1
                i++
                continue
            }
            if (!c || t.Rango(c - 1, c) = "`r")
                num := num ? num + 1 : t.Saltos(c) + 1, Gfx.Texto(String(num), 2, this.zy + y, this.zx - 18, al, tam, c = act ? P.texto : P.texto3, 2)
            i++
        }
        this.ClipFin()
    }
    static BarraV(W) {                                      ; barra de desplazamiento del texto
        t := this.Doc, n := t.S(0xBA), vis := Max(1, Floor(this.zh * Gfx.esc / Max(1, this.AltoLinea(t)))), mx := n - vis
        this.Hit("barrav", W - 15, this.zy, 15, this.zh, 0, ObjBindMethod(this, "BarraVB"))
        if (mx <= 0)
            return
        f := Min(mx, t.S(0xCE)), al := Max(28, this.zh * vis / n), y := this.zy + (this.zh - al) * f / mx, an := this.presion = "barrav" || this.sobre = "barrav" ? 7 : 3
        Gfx.Caja(W - 5 - an, y, an, al, an / 2, Tema.P.texto3)
    }
    static BarraVB(x, y, doble) {
        t := this.Doc, n := t.S(0xBA), vis := Max(1, Floor(this.zh * Gfx.esc / Max(1, this.AltoLinea(t)))), mx := n - vis
        if (mx <= 0)
            return
        al := Max(28, this.zh * vis / n), y0 := this.zy + (this.zh - al) * Min(mx, t.S(0xCE)) / mx, d := y >= y0 && y <= y0 + al ? y - y0 : al / 2
        mv(px, py) {
            t.S(0xB6, 0, Round(Max(0, Min(1, (py - d - this.zy) / Max(1, this.zh - al))) * mx) - t.S(0xCE))
        }
        mv(x, y), this.arrastre := mv
    }
    static PintaEstado(W, H) {
        P := Tema.P, t := this.Doc, y := H - 28, q := t.Sel
        Gfx.Caja(0, y, W, 40, 0, P.fondo | (Tema.opaco ? 0xFF000000 : 0)), Gfx.Linea(0, y + 0.5, W, y + 0.5, P.borde)
        this.Hit("estado", 0, y, W, 28)
        if (Gfx.Fuera(0, y, W, 28) || this.dlg && this.dlg.campo = "")
            q := t.Sel
        if (this.avisoT != "")
            Gfx.Texto(this.avisoT, 18, y, W - 330, 27, 12.5, P.acento, 0, "s", true)
        else {
            c := q[2], i := t.Rico && (e := Rico.EnFila(t, c)) ? Min(c, Rico.Celda(t, e.a, e.c)[1]) : t.Inicio(c), s := "Lín " Mil(t.Saltos(c) + 1) ", Col " Mil(c - i + 1), an := Gfx.Mide(s, 12.5) + 16
            this.Boton("e.ln", 10, y, an, s, () => this.IrA()), n := t.Largo()
            s := q[2] > q[1] ? Mil(q[2] - q[1]) " de " Mil(n - this.ocultos) " caracteres" : Mil(n - this.ocultos) (n - this.ocultos = 1 ? " carácter" : " caracteres") (this.palabras >= 0 ? "   ·   " Mil(this.palabras) (this.palabras = 1 ? " palabra" : " palabras") : "")
            Gfx.Texto(s, 10 + an + 10, y, W - an - 330, 27, 12.5, P.texto3, 0, "n", true)
        }
        x := W - 10
        for r in [["e.tipo", t.md ? "Markdown" : "Texto", "PasaMd"], ["e.cod", t.cod, "MenuCod"], ["e.eol", Arch.nomE[t.eol], "MenuEol"], ["e.zoom", this.zoomT " %", "MenuZoom"]]
            an := Gfx.Mide(r[2], 12.5) + 18, x -= an, this.Boton(r[1], x, y, an, r[2], ObjBindMethod(this, r[3], x, y)), x -= 2
    }
    static Boton(id, x, y, w, t, fn) {
        this.Fondo(id, x, y + 3, w, 22, 5), Gfx.Texto(t, x, y, w, 27, 12.5, Tema.P.texto2, 1), this.Hit(id, x, y + 3, w, 22, fn)
    }
    static MenuCod(x, y) {
        L := [], t := this.Doc, L.Push(this.Rotulo("Guardar con"))
        for c in Arch.cods
            L.Push(this.I(c, "", this.CodFn(c), c = t.cod))
        if (t.ruta != "" && !t.mod) {
            L.Push("-", this.Rotulo("Volver a leer como"))
            for c in ["UTF-8", "ANSI", "UTF-16 LE"]
                L.Push(this.I(c, "", this.LeeFn(c)))
        }
        this.Menu("cod", x, y, L, 190, 0, true)
    }
    static Rotulo(t) => {t: t, k: "", fn: 0, on: 0, si: false}
    static CodFn(c) => () => this.PonFmt("cod", c)
    static LeeFn(c) => () => this.Reabre(c)
    static EolFn(c) => () => this.PonFmt("eol", c)
    static ZoomFn(z) => () => this.PonZoomT(z)
    static PonFmt(k, v) {
        t := this.Doc
        if (t.%k% = v)
            return
        t.%k% := v
        if (t.ruta != "" || !t.Vacia)
            t.mod := true, t.guardado := Chr(1), t.borr := false, this.Titular()
    }
    static MenuEol(x, y) {
        L := []
        for c in Arch.eols
            L.Push(this.I(Arch.nomE[c], "", this.EolFn(c), c = this.Doc.eol))
        this.Menu("eol", x, y, L, 190, 0, true)
    }
    static MenuZoom(x, y) {
        L := []
        for z in [50, 75, 100, 125, 150, 200, 300]
            L.Push(this.I(z " %", "", this.ZoomFn(z), z = this.zoomT))
        this.Menu("zoom", x, y, L, 110, 0, true)
    }

    ; ── Ajustes ────────────────────────────────────────────────────────
    static modos := ["Sistema", "Oscuro", "Claro"], intensidades := ["Más transparente", "Normal", "Más opaco"], origenes := ["Automático", "Windows", "Fondo de pantalla"], zooms := [90, 100, 110, 125], tabs := [2, 4, 8]
    static VAjus(x, y, w, h) {
        P := Tema.P, an := Min(860, w - 48), xi := x + (w - an) / 2, wi := an
        yy := this.AbreZona("ajus", x, y, w - 2, h - 2)
        yy := this.Titulo("Ajustes", "Los cambios se aplican al instante y quedan guardados.  ·  Versión " this.version, xi, yy) - 4
        F := (t, s, al := 62) => (Gfx.Caja(xi, yy, wi, al, 7, P.fun), Gfx.Borde(xi, yy, wi, al, 7, P.borde), Gfx.Texto(t, xi + 16, yy + 10, wi - 260, 22, 14, P.texto, 0, "n", true), Gfx.Texto(s, xi + 16, yy + 32, wi - 260, 18, 12, P.texto3, 0, "n", true), yy += al + 5, yy - al - 5)
        S := (t) => (Gfx.Texto(t, xi + 2, yy + 6, 300, 24, 13, P.texto2, 0, "s"), yy += 34)
        cx := xi + wi - 214, K := (id, q, L, i, fn) => this.Combo(id, cx, q + 13, 200, 36, L, i, fn)
        AC := () => (S("Actualizaciones"), q := F(Actualiza.Titulo, Actualiza.Detalle), Actualiza.Boton(cx, q + 13, 200), q := F("Buscar actualizaciones automáticamente", Actualiza.DetCada), this.Combo("asac", cx, q + 13, 200, 36, Actualiza.cadaT, Actualiza.Cual, (i) => Actualiza.PonCada(i)))
        AC()                                                ; siempre primero, así el botón no cambia de lugar
        S("Idioma"), K("aidm", F("Idioma de los menús y botones", "Language · Idioma"), Lengua.nombres, Lengua.lang = "en" ? 2 : 1, ObjBindMethod(this, "PonIdioma"))
        S("Texto")
        K("afue", F("Letra", "Con la que se ve y se imprime el texto"), this.fuentes, this.Ind(this.fuentes, this.fuente), ObjBindMethod(this, "PonVal", "fuente", this.fuentes))
        L := []
        for v in this.tams
            L.Push(v " puntos")
        K("atam", F("Tamaño", "También podés acercar con Ctrl y la rueda del mouse"), L, this.Ind(this.tams, this.tamF, 5), ObjBindMethod(this, "PonVal", "tamF", this.tams))
        q := F("Ajuste de línea", "Las líneas largas siguen en el renglón de abajo"), this.Llave("aaju", xi + wi - 58, q + 20, this.ajuste, () => this.Alterna("ajuste"))
        q := F("Números de línea", "Al costado izquierdo"), this.Llave("anum", xi + wi - 58, q + 20, this.numeros, () => this.Alterna("numeros"))
        q := F("Barra de estado", "Línea, columna, palabras, codificación y avisos"), this.Llave("aest", xi + wi - 58, q + 20, this.verEst, () => this.Alterna("verEst"))
        K("atab", F("Ancho de la tabulación", "Cuánto avanza la tecla Tab"), ["2 espacios", "4 espacios", "8 espacios"], this.Ind(this.tabs, this.tabN, 2), ObjBindMethod(this, "PonVal", "tabN", this.tabs))
        q := F("Tab escribe espacios", "En lugar de un carácter de tabulación"), this.Llave("ates", xi + wi - 58, q + 20, this.tabEsp, () => this.tabEsp := !this.tabEsp)
        q := F("Mantener la sangría", "Enter empieza a la misma altura que la línea anterior"), this.Llave("asan", xi + wi - 58, q + 20, this.sangria, () => this.sangria := !this.sangria)
        S("Escritura")
        q := F("Formato", "Barra con títulos, negrita, listas y tablas. Se guarda como Markdown"), this.Llave("afmt", xi + wi - 58, q + 20, this.fmtOn, () => (this.fmtOn := !this.fmtOn, this.Refresca()))
        q := F("Corrector ortográfico", Orto.estado = -1 && this.orto ? "Windows no tiene un diccionario instalado para tu idioma" : "Subraya los errores. Clic derecho en la palabra para ver sugerencias"), this.Llave("aort", xi + wi - 58, q + 20, this.orto, () => this.PonOrto())
        if (Orto.Idiomas().Length > 1) {
            L := ["Automático"]
            for v in Orto.Idiomas()
                L.Push(v)
            K("aidi", F("Idioma del corrector", this.idiomaO = "" ? "El de tu Windows: " Orto.idioma : "Los que tenés instalados en Windows"), L, this.idiomaO = "" ? 1 : this.Ind(L, this.idiomaO), (i) => (this.idiomaO := i = 1 ? "" : Orto.nombres[i - 1], Orto.Init()))
        }
        q := F("Autocorrección", "Al terminar una palabra, corrige solo los errores que Windows tiene claros"), this.Llave("aaut", xi + wi - 58, q + 20, this.autoC, () => this.autoC := !this.autoC)
        S("Archivos")
        q := F("Guardado automático", "Guarda solo, cada pocos segundos, los archivos que ya tienen nombre"), this.Llave("aagu", xi + wi - 58, q + 20, this.autoG, () => this.autoG := !this.autoG)
        q := F("Versiones anteriores", "Conserva las últimas 20 versiones de cada archivo que guardás"), this.Llave("aver", xi + wi - 58, q + 20, this.versOn, () => this.versOn := !this.versOn)
        q := F("Archivos recientes", "Muestra los últimos que abriste en el menú Archivo"), this.Llave("arct", xi + wi - 58, q + 20, this.recOn, () => (this.recOn := !this.recOn, this.recOn ? 0 : this.recientes := []))
        K("aven", F("Abrir archivos en", "Cuando los abrís desde el Explorador"), ["Una pestaña nueva", "Una ventana nueva"], this.abrirV ? 2 : 1, (i) => this.abrirV := i = 2)
        S("Impresión")
        q := F("Nombre del archivo arriba", "En cada hoja impresa"), this.Llave("aica", xi + wi - 58, q + 20, this.impCab, () => this.impCab := !this.impCab)
        q := F("Número de página abajo", "Los márgenes se cambian en Archivo → Configurar página"), this.Llave("aipa", xi + wi - 58, q + 20, this.impPag, () => this.impPag := !this.impPag)
        S("Al cerrar")
        q := F("Cerrar sin preguntar", this.recordar ? "No pregunta nada: al volver está todo como lo dejaste, incluso sin guardar" : "Desactivado: pregunta si querés guardar cada archivo con cambios"), this.Llave("arec", xi + wi - 58, q + 20, this.recordar, () => this.recordar := !this.recordar)
        S("Apariencia")
        K("amat", F("Material de la ventana", Tema.material = "Sólido" ? "Tono liso, sin transparencia" : Tema.plano ? (Tema.material = "Acrílico" && Tema.motor = "Automático" && !Tema.SinTransp() ? "Gris acrílico liso, igual que en rustyfiles" : "Tono liso: tu Windows no está mostrando la transparencia") : Tema.falso ? (Papel.Vivo() ? "Vidrio en vivo: se ve lo que hay detrás de la ventana" : "Dibujado por el programa con tu fondo de pantalla") : "Dibujado por Windows"), Tema.materiales, this.Ind(Tema.materiales, Tema.material), ObjBindMethod(this, "PonTema", "material", Tema.materiales))
        K("aton", F("Color de fondo", Tema.opaco && Tema.P.oscuro ? "El de cada material, o el gris azulado del tema graphite de rustyfiles" : "Se nota en el tema oscuro y con el fondo liso"), Tema.tonos, this.Ind(Tema.tonos, Tema.tono), ObjBindMethod(this, "PonTema", "tono", Tema.tonos))
        K("amot", F("Origen del efecto", Tema.motor = "Fondo de pantalla" ? "Todos los materiales, menos Sólido, muestran tu fondo desenfocado" : "Automático elige lo mejor para cada material"), this.origenes, this.Ind(this.origenes, Tema.motor), ObjBindMethod(this, "PonMotor"))
        K("aint", F("Transparencia", Tema.opaco ? "Con este material no cambia nada: el fondo es liso" : "Cuánto se ve lo que hay detrás"), this.intensidades, this.Ind(this.intensidades, Tema.intens), ObjBindMethod(this, "PonTema", "intens", this.intensidades))
        if (Tema.material = "HyperGlass" && !Tema.plano) {   ; HyperGlass: los mismos ajustes que rustyfiles
            K("avmo", F("Motor del vidrio", Tema.vidrioWin ? Tema.porque : "Propio: todos los ajustes, quieto al arrastrar"), ["Windows", "Propio"], Tema.vidrioWin ? 1 : 2, (i) => this.PonVidrio("vidrioWin", i = 1))
            if Tema.UsaWindows() {                           ; el desenfoque lo pone Windows: solo se elige el tinte y la capa
                q := F("Configuración de HyperGlass", "Los cambios se ven al instante"), this.BTexto("avre", xi + wi - 214, q + 13, 200, 36, "Restablecer valores", () => this.PonVidrio("todo"))
                for r in [["tinte", "Tinte", "Cuánto tono del tema va encima del vidrio"], ["capa", "Capa de superficie", "Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"]] {
                    q := F(r[2], r[3]), cl := r[1]                ; ojo: no usar «k», que es la misma variable que K
                    this.Desliza("av" cl, xi + wi - 214, q + 31, 160, Tema.%cl% / 100, this.VidrioFn(cl))
                    Gfx.TextoC(Tema.%cl%, xi + wi - 50, q + 20, 36, 22, 13, P.texto2, 2)
                }
            } else {
                q := F("Ver lo que hay detrás", !Papel.vivoOk ? "Tu Windows no lo permite: se ve el fondo de pantalla" : Tema.vivo ? "En vivo: íconos y ventanas de atrás" : "Solo el fondo de pantalla. La ventana sale en las capturas")
                this.Llave("avvi", xi + wi - 58, q + 20, Tema.vivo && Papel.vivoOk, () => this.PonVidrio("vivo"))
                if Papel.Vivo() {
                    q := F("Configuración de HyperGlass", "Los cambios se ven al instante"), this.BTexto("avre", xi + wi - 214, q + 13, 200, 36, "Restablecer valores", () => this.PonVidrio("todo"))
                    for r in [["escarcha", "Escarcha", "Cuánto se desenfoca. En 0 es transparente"]
                        , ["tinte", "Tinte", "Cuánto tono del tema va encima del vidrio"]
                        , ["refraccion", "Refracción de bordes", "Cuánto desvían los bordes lo de atrás"], ["saturacion", "Saturación de color", "Qué tan intensos se ven los colores"]
                        , ["capa", "Capa de superficie", "Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"]] {
                        q := F(r[2], r[3]), cl := r[1]                ; ojo: no usar «k», que es la misma variable que K
                        this.Desliza("av" cl, xi + wi - 214, q + 31, 160, Tema.%cl% / 100, this.VidrioFn(cl))
                        Gfx.TextoC(Tema.%cl%, xi + wi - 50, q + 20, 36, 22, 13, P.texto2, 2)
                    }
                    q := F("Sin refracción si está maximizada", "Desactiva la refracción de bordes en las ventanas maximizadas"), this.Llave("avrm", xi + wi - 58, q + 20, Tema.refMax, () => this.PonVidrio("refMax"))
                    q := F("Congelar el vidrio cuando no esté al frente", "Guarda la última imagen y gasta menos"), this.Llave("avco", xi + wi - 58, q + 20, Tema.congela, () => this.PonVidrio("congela"))
                }
            }
        }
        K("amod", F("Tema", "Oscuro, claro o el que use Windows"), this.modos, this.Ind(this.modos, Tema.modo), ObjBindMethod(this, "PonTema", "modo", this.modos))
        q := F("Color de acento", Tema.acento = "Sistema" ? "Sistema (el de Windows)" : Tema.acento), px := xi + wi - 14 - Tema.ordenCol.Length * 28
        for n in Tema.ordenCol {
            c := n = "Sistema" ? 0 : 0xFF000000 | Tema.colores[n][P.oscuro ? 1 : 2], id := "ac" n, mx := px + 14
            if c
                Gfx.Punto(mx, q + 31, 9, c)
            else
                Gfx.Aro(mx, q + 31, 8.5, P.texto2, 1.4), Gfx.Texto("A", mx - 9, q + 21, 18, 19, 11, P.texto2, 1, "s")
            if (Tema.acento = n)
                Gfx.Aro(mx, q + 31, 12, P.texto, 1.6)
            else if (this.sobre == id)
                Gfx.Aro(mx, q + 31, 12, P.texto3, 1.2)
            this.Hit(id, px, q + 17, 28, 28, ObjBindMethod(this, "PonAc", n)), px += 28
        }
        K("azoo", F("Tamaño de la interfaz", "Agranda o achica menús y botones"), ["90 %", "100 %", "110 %", "125 %"], this.Ind(this.zooms, this.escala, 2), ObjBindMethod(this, "PonZoom"))
        K("alet", F("Letra de los menús", "Nítido usa el ClearType de Windows cuando el fondo es liso"), ["Nítido", "Suave"], Gfx.letra = "Suave" ? 2 : 1, ObjBindMethod(this, "PonLetra"))
        q := F("Animaciones", "Al minimizar, maximizar y pasar el mouse"), this.Llave("aani", xi + wi - 58, q + 20, this.animV, () => this.AlternaAnim())
        S("Windows")
        q := F("Abrir los .txt con " this.nombre, "Te lleva a Configuración. Windows pide que lo elijas vos"), id := "apre"
        this.Fondo(id, cx, q + 13, 200, 36, 6, P.num), Gfx.Borde(cx, q + 13, 200, 36, 6, P.borde), Gfx.Texto("Abrir Configuración", cx, q + 12, 200, 36, 13.5, P.texto, 1)
        this.Hit(id, cx, q + 13, 200, 36, () => this.Predet())
        Gfx.Texto("Hecho por EsqueletonBX con AutoHotkey 2.0.35. No necesitás instalar AutoHotkey para usarlo.", xi + 2, yy + 8, wi, 22, 12, P.texto3), yy += 44
        this.CierraZona("ajus", yy)
    }
    static Desliza(id, x, y, w, v, fn) {                    ; control deslizante de 0 a 1
        P := Tema.P, v := Max(0, Min(1, v)), px := x + 7 + (w - 14) * v, enc := this.sobre == id || this.presion == id
        Gfx.Caja(x + 4, y - 2, w - 8, 4, 2, P.texto3 & 0xFFFFFF | 0x60000000), Gfx.Caja(x + 4, y - 2, Max(4, px - x - 4), 4, 2, P.acento)
        Gfx.Punto(px, y, 7.5, P.tarjeta), Gfx.Aro(px, y, 7.5, P.borde, 1), Gfx.Punto(px, y, enc ? 5.4 : 4.4, P.acento)
        this.Hit(id, x - 4, y - 14, w + 8, 28, 0, ObjBindMethod(this, "DeslizaBaja", x, w, fn))
    }
    static DeslizaBaja(x, w, fn, mx, my, doble) {
        mv := (ax, ay) => fn.Call(Max(0, Min(1, (ax - x - 7) / (w - 14))))
        mv.Call(mx, my), this.arrastre := mv
    }
    static VidrioFn(k) => (v) => this.PonVidrio(k, Round(v * 100))
    static PonVidrio(k, v := "") {                          ; v vacío: da vuelta una llave
        if (k = "vidrioWin") {                              ; cambia el motor: se vuelve a aplicar el material
            Tema.vidrioWin := v, this.AplicaTema(), SetTimer(ObjBindMethod(this, "GuardaCfg"), -700)
            return
        }
        if (k = "todo") {                                   ; vuelve a los valores de fábrica
            for cl, d in Tema.vidrioD
                Tema.%cl% := d
            Tema.Arma(), Papel.reg := "", this.Refresca()
        } else if (v = "") {
            Tema.%k% := !Tema.%k%
            if (k = "vivo")
                this.AplicaTema()                           ; cambia si la ventana sale o no en las capturas
            else
                Papel.reg := "", this.Refresca()
        } else if (Tema.%k% != v) {
            Tema.%k% := v, Papel.reg := ""
            if (k = "capa" || k = "tinte" && Tema.UsaWindows())     ; cambian los colores de los fondos
                Tema.Arma()
            this.Refresca()
        }
        SetTimer(ObjBindMethod(this, "GuardaCfg"), -700)
    }
    static Predet() {
        try Run("ms-settings:defaultapps" (VerCompare(A_OSVersion, "10.0.22000") >= 0 ? "?registeredAppUser=" StrReplace(this.nombre, " ", "%20") : ""))
        catch
            this.vista := "edit", this.Aviso("No se pudo abrir Configuración")
    }
    static PonVal(k, L, i) {
        this.%k% := L[i], this.VisteTodas()
    }
}
; quita medio emoji de las puntas: una expresión regular no acepta caracteres cortados
Sano(s) {
    if (s != "" && (NumGet(StrPtr(s), "ushort") & 0xFC00) = 0xDC00)
        s := SubStr(s, 2)
    if (s != "" && (NumGet(StrPtr(s), (StrLen(s) - 1) * 2, "ushort") & 0xFC00) = 0xD800)
        s := SubStr(s, 1, -1)
    return s
}
Mil(n) => RegExReplace(String(n), "\B(?=(\d{3})+$)", Lengua.lang = "en" ? "," : ".")
