package main

import (
	"math"
	"slices"
)

// Pegelautomatik. Handymikrofone liefern je nach Gerät sehr unterschiedliche Lautstärken. Die Automatik
// stellt die Verstärkung so ein, dass Gesang vom Handy im Spiel etwa so laut ankommt wie der vom
// Funkmikrofon. Sie lernt nur beim Singen und hebt Hintergrundgeräusche nie über die Ansprechschwelle.

const (
	minPegel, maxPegel = 0.25, 16.0 // −12 bis +24 dB
	zielStandard       = 0.45       // solange noch kein Funkmikrofon gemessen wurde
	fensterZahl        = 300        // 30 s zu je 100 ms
	genugLaut          = 15         // erst ab 1,5 s Gesang urteilen
	einpegelDauer      = 5          // s
)

// lautheit merkt sich die Spitzenwerte (0..1) der letzten 30 s in Fenstern von 100 ms.
type lautheit struct {
	werte  []float64
	i      int
	spitze int
	n      int
}

func (l *lautheit) neu(v float64) {
	if len(l.werte) < fensterZahl {
		l.werte = append(l.werte, v)
		return
	}
	l.werte[l.i] = v
	l.i = (l.i + 1) % fensterZahl
}

func (l *lautheit) hoere(ein []int16, rate int) {
	for _, w := range ein {
		l.spitze = max(l.spitze, abs(int(w)))
	}
	if l.n += len(ein); l.n >= rate/10 {
		l.neu(float64(l.spitze) / 32768)
		l.spitze, l.n = 0, 0
	}
}

func (l *lautheit) leeren() { *l = lautheit{} }

// gesang liefert die typische Lautstärke beim Singen und die Ruhelautstärke. ok ist falsch, solange
// sich Gesang nicht deutlich (10 dB) vom Hintergrund abhebt.
func (l *lautheit) gesang() (laut, ruhe float64, ok bool) {
	if len(l.werte) < genugLaut {
		return 0, 0, false
	}
	s := slices.Clone(l.werte)
	slices.Sort(s)
	ruhe = s[len(s)/20]
	ab, _ := slices.BinarySearch(s, math.Max(0.003, 3*ruhe))
	s = s[ab:]
	if len(s) < genugLaut {
		return 0, ruhe, false
	}
	return s[len(s)*8/10], ruhe, true
}

// verstaerkung berechnet den Pegel, der laut auf ziel bringt und ruhe unter der Schwelle lässt.
func verstaerkung(laut, ruhe, ziel, schwelle float64) float64 {
	v := ziel / math.Max(laut, 1e-4)
	if ruhe > 0 && schwelle > 0 {
		v = math.Min(v, math.Max(1, 0.7*schwelle/ruhe))
	}
	return math.Max(minPegel, math.Min(maxPegel, v))
}

// pegelZiel ist die Lautstärke der Funkmikrofone beim Singen, zuletzt gemessen oder gemerkt.
func (z *zentrale) pegelZiel() float64 {
	if z.ziel == 0 {
		return zielStandard
	}
	return z.ziel
}

// pegelTakt läuft einmal je Sekunde und Telefon.
func (z *zentrale) pegelTakt(t *telefon) {
	if t.einpegeln > 0 {
		if t.einpegeln--; t.einpegeln > 0 {
			return
		}
		s := slices.Clone(t.probe.werte)
		slices.Sort(s)
		if len(s) < genugLaut || s[len(s)*7/10] < 0.003 {
			t.senden(obj{"a": "einpegeln", "ok": false})
			return
		}
		t.pegel, t.pegelHand = verstaerkung(s[len(s)*7/10], 0, z.pegelZiel(), z.stand.schwelle), false
		t.laut.leeren()
		z.pegelMerken(t)
		t.senden(obj{"a": "einpegeln", "ok": true})
		return
	}
	if t.pegelHand || !t.aktiv || z.stand.lage != "singen" {
		return
	}
	laut, ruhe, ok := t.laut.gesang()
	if !ok {
		return
	}
	// In kleinen Schritten nachführen, damit keine Zeile anders bewertet wird als die vorige
	v := verstaerkung(laut, ruhe, z.pegelZiel(), z.stand.schwelle) / t.pegel
	if v > 1.1 || v < 0.9 {
		schritt := 1.25
		if v > 2 {
			schritt = 1.7 // weit daneben: in wenigen Sekunden hörbar werden
		}
		t.pegel *= math.Max(0.75, math.Min(schritt, v))
	}
}

func (z *zentrale) pegelMerken(t *telefon) {
	z.einst.merke(t.id, func(g *geraetCfg) { g.Pegel, g.PegelHand = math.Round(t.pegel*100)/100, t.pegelHand })
}

// liedWechsel: Zu Beginn neu zuhören, am Ende das Gelernte merken.
func (z *zentrale) liedWechsel(beginnt bool) {
	if beginnt {
		z.funk.leeren()
	} else if laut, _, ok := z.funk.gesang(); ok {
		z.ziel = math.Max(0.2, math.Min(0.8, laut))
		z.einst.Lock()
		z.einst.FunkPegel = math.Round(z.ziel*1000) / 1000
		z.einst.sichern()
		z.einst.Unlock()
	}
	for _, t := range z.telefone {
		if beginnt {
			t.laut.leeren()
		} else if !t.pegelHand {
			z.pegelMerken(t)
		}
	}
}
