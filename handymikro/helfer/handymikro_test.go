package main

import (
	"bytes"
	"encoding/binary"
	"math"
	"math/rand"
	"slices"
	"testing"
)

// Sinus mit ungenauer Uhr und falscher Rate: Zeitlage und Tonhöhe müssen stimmen, ohne Sprünge.
func TestStromHaeltZeitUndTon(t *testing.T) {
	const rate, f = 24000, 440.0
	drift := 1.0002 // Telefon läuft 200 ppm zu schnell
	var s strom
	aus := map[int64]int16{}
	const n = 480
	for b := 0; b < 1500; b++ {
		ein := make([]int16, n)
		beginn := 5e6 + float64(b*n)/(rate*drift)*1e6
		for i := range ein {
			ein[i] = int16(20000 * math.Sin(2*math.Pi*f*(beginn/1e6+float64(i)/(rate*drift))))
		}
		start, w := s.block(uint32(b), beginn+rand.Float64()*3000, rate, ein, 1)
		for i, v := range w {
			aus[start+int64(i)] = v
		}
	}
	// Phase am Ende gegen den wahren Zeitverlauf vergleichen
	var beste float64
	var besteV int
	for v := -96; v <= 96; v++ {
		var sum float64
		for i := int64(0); i < 9600; i++ {
			k := int64(5*48000+30*48000-20000) + i
			sum += float64(aus[k]) * math.Sin(2*math.Pi*f*float64(k+int64(v))/48000)
		}
		if sum > beste {
			beste, besteV = sum, v
		}
	}
	if ms := math.Abs(float64(besteV)) / 48; ms > 2 && math.Abs(ms-1000/f) > 2 {
		t.Fatalf("Zeitlage %d Werte daneben", besteV)
	}
	if beste < 0.95*20000*9600/2 {
		t.Fatalf("Ton verfälscht, Übereinstimmung nur %.2f", beste/(20000*9600/2))
	}
}

func TestStromFuelltLueckeNach(t *testing.T) {
	var s strom
	ein := func(v int16) []int16 { return bytesWiederholt(v, 240) }
	var starts [6]int64
	for l := uint32(0); l < 6; l++ {
		if l == 2 {
			continue
		}
		starts[l], _ = s.block(l, float64(l)*10000, 24000, ein(int16(l)), 1)
	}
	if !s.fehlt(2) {
		t.Fatal("Lücke nicht bemerkt")
	}
	st, w := s.block(2, 0, 24000, ein(2), 1)
	if d := st - (starts[1] + 480); d < -8 || d > 8 || len(w) != 480 {
		t.Fatalf("Nachgereichtes Paket liegt %d Werte daneben, Länge %d", d, len(w))
	}
	if s.fehlt(2) || s.verluste != 0 {
		t.Fatal("Lücke gilt weiter als offen")
	}
	if _, w := s.block(2, 0, 24000, ein(2), 1); w == nil {
		t.Skip()
	}
}

func bytesWiederholt(v int16, n int) []int16 {
	a := make([]int16, n)
	for i := range a {
		a[i] = v
	}
	return a
}

func TestUhrabgleich(t *testing.T) {
	const wahr = 123456789.0
	var u uhrabgleich
	var daneben []float64 // µs, über viele Abläufe mit festen Startwerten: Zufall allein lässt die Prüfung nicht kippen
	for lauf := int64(0); lauf < 400; lauf++ {
		r := rand.New(rand.NewSource(lauf))
		u = uhrabgleich{}
		for i := 0; i < 200; i++ {
			h0 := float64(i) * 1e6
			hin, zurueck := 2000+r.ExpFloat64()*20000, 2000+r.ExpFloat64()*20000
			p1 := h0 + hin + wahr
			u.neu(h0, p1, p1+100, h0+hin+100+zurueck)
		}
		b, ok := u.beste()
		if !ok {
			t.Fatal("kein Abgleich")
		}
		daneben = append(daneben, math.Abs(b.versatz-wahr))
	}
	slices.Sort(daneben)
	if daneben[200] > 2000 || daneben[380] > 4000 || daneben[399] > 10000 {
		t.Fatalf("Versatz daneben: Mitte %.0f, 95 %% %.0f, schlimmstens %.0f µs", daneben[200], daneben[380], daneben[399])
	}
	u.neu(1, 5, 4, 9) // unsinnige Werte ändern nichts
	u.neu(10, 5, 6, 1)
	if len(u.proben) > 32 {
		t.Fatal("alte Proben bleiben liegen")
	}
}

func TestVerzugGrenzen(t *testing.T) {
	var v verspaetung
	if v.verzug() != 120 {
		t.Fatal("Startwert")
	}
	for i := 0; i < 3000; i++ {
		v.neu(30 + rand.Float64()*20)
	}
	if w := v.verzug(); w < 70 || w > 80 {
		t.Fatalf("Verzug %d", w)
	}
	for i := 0; i < 3000; i++ {
		v.neu(900)
	}
	if v.verzug() != 350 {
		t.Fatal("Obergrenze")
	}
}

func TestTonpaketeUnsinn(t *testing.T) {
	z := &zentrale{aus: &spielausgabe{w: &bytes.Buffer{}}, telefone: map[token]*telefon{}}
	te := &telefon{z: z, mikro: true, platz: 1, pegel: 1, post: make(chan []byte, 4)}
	z.telefone[te.tok] = te
	te.uhr.neu(0, 0, 0, 0)
	z.einst = ladeEinstellungen(t.TempDir())
	r := rand.New(rand.NewSource(1))
	for i := 0; i < 20000; i++ {
		b := make([]byte, r.Intn(200))
		r.Read(b)
		if len(b) > 20 {
			b[0], b[1] = 'H', 1
			if i%2 == 0 {
				binary.LittleEndian.PutUint32(b[14:], 24000)
				binary.LittleEndian.PutUint16(b[18:], uint16(r.Intn(100)))
				binary.LittleEndian.PutUint64(b[6:], u64(r.Float64()*1e9))
			}
		}
		z.ton(te, b)
	}
}

func FuzzQR(f *testing.F) {
	f.Add("http://192.168.178.20:8050/?pin=1234")
	f.Fuzz(func(t *testing.T, s string) { qrCode(s) })
}

// Leises Handy, lautes Funkmikrofon: Die Automatik muss angleichen, ohne den Hintergrund hörbar zu machen.
func TestPegelautomatik(t *testing.T) {
	z := &zentrale{aus: &spielausgabe{w: &bytes.Buffer{}}, telefone: map[token]*telefon{}, einst: ladeEinstellungen(t.TempDir())}
	te := &telefon{z: z, id: "pruefung-1", aktiv: true, pegel: 1, post: make(chan []byte, 400)}
	z.telefone[te.tok] = te
	z.stand.schwelle = 0.1
	z.liedWechsel(true)
	z.stand.lage = "singen"
	block := func(v float64) []int16 { return bytesWiederholt(int16(v*32768), 240) }
	r := rand.New(rand.NewSource(3))
	for s := 0; s < 60; s++ {
		for i := 0; i < 100; i++ {
			v, f := 0.005, 0.02 // Atempause mit etwas Musik im Raum
			if s%4 != 3 {
				v, f = 0.05*(0.7+0.3*r.Float64()), 0.5*(0.7+0.3*r.Float64())
			}
			te.laut.hoere(block(v), 24000)
			if i%10 == 0 {
				z.funk.neu(f)
			}
		}
		z.pegelTakt(te)
	}
	if a := 0.05 * te.pegel; a < 0.36 || a > 0.52 {
		t.Fatalf("Gesang kommt mit %.2f an, Verstärkung %.1f", a, te.pegel)
	}
	z.liedWechsel(false)
	if z.ziel < 0.4 || z.ziel > 0.55 || z.einst.Telefone["pruefung-1"].Pegel < 5 {
		t.Fatalf("Ziel %.2f, gemerkt %+v", z.ziel, z.einst.Telefone)
	}
	// Nur Hintergrund: nichts anheben. Von Hand: nichts ändern.
	vor := te.pegel
	z.liedWechsel(true)
	for i := 0; i < 3000; i++ {
		te.laut.hoere(block(0.006), 24000)
	}
	z.pegelTakt(te)
	if te.pegel != vor {
		t.Fatal("Hintergrund verändert den Pegel")
	}
	if v := verstaerkung(0.02, 0.01, 0.5, 0.1); v*0.01 >= 0.1 {
		t.Fatalf("Hintergrund käme über die Schwelle (%.1f)", v)
	}
	// Einpegeln auf Knopfdruck
	te.pegelHand, te.einpegeln = true, 1
	for i := 0; i < 400; i++ {
		te.probe.hoere(block(0.1), 24000)
	}
	z.pegelTakt(te)
	if a := 0.1 * te.pegel; a < 0.35 || a > 0.6 || te.pegelHand {
		t.Fatalf("Einpegeln ergibt %.2f", a)
	}
}

// Funkmikrofone mit Rauschsperre liefern in Pausen reine Stille, der Zielpegel muss trotzdem gelernt werden.
func TestFunkpegelMitRauschsperre(t *testing.T) {
	z := &zentrale{aus: &spielausgabe{w: &bytes.Buffer{}}, telefone: map[token]*telefon{}, einst: ladeEinstellungen(t.TempDir())}
	z.spielZeile([]string{"lage", "singen", "", ""})
	for i := 0; i < 250; i++ {
		z.spielZeile([]string{"funkpegel", "1", []string{"620", "0"}[i/20%2]})
	}
	z.spielZeile([]string{"lage", "menue", "", ""})
	if z.ziel < 0.6 || z.ziel > 0.64 || z.einst.FunkPegel != 0.62 {
		t.Fatalf("Ziel %.2f, gemerkt %.2f", z.ziel, z.einst.FunkPegel)
	}
}
