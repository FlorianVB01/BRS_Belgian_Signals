# Belgische seinen voor Transport Fever 3 (brs_belgian_signals, revisie 121)

Vier Belgische seinen naar Infrabel-model. Het zijn echte seinen van het spel: het spel beslist
stop of door, de mod toont het Belgische seinbeeld en kleedt de mast aan.

## De seinen (menu Spoorseinen)

**Groot stopsein**

| Seinbeeld | Wanneer |
|---|---|
| Rood | rusttoestand: stoppen zolang er geen rijweg naar dit sein is ingesteld |
| Dubbel geel | vrij, maar het volgende groot sein toont rood |
| Groen | vrij |
| Groen-geel horizontaal + cijfer | vrij; vanaf het volgende sein geldt het cijfer × 10 km/u (bouwoptie "Snelheidsbeperking vanaf dit sein", 1–16) |
| Groen-geel verticaal | vrij; korte sectie na het volgende sein |
| Dubbel geel + U + witte 4 | doodspoor: het sein merkt zelf dat het spoor erachter doodloopt (of je zet het vast); nooit groen, 40 km/u tot aan de stootbok |
| Rood + maanwit + witte 4 | witte lamp op Ja: het spel geeft vrij; doorrit aan 40 km/u tot het volgende groot sein |
| Keper (bovenpaneel) | het volgende groot sein is van het andere regime |

Bouwopties: snelheidsbeperking (1–16; "Automatisch" doet nog niets), bovenpaneel, onderpaneel,
doodspoor (Automatisch/Altijd/Nooit), witte lamp, regime (Auto / NS / TS), kenmerkbord (M-F.10 / MX-F.10), telefoonkast,
witte driehoek (1–12, geen 4), kant van het spoor, een- of tweerichting.

**Verwittigingssein** – dubbel geel als het volgende groot sein rood toont, groen-geel met cijfer
bij een aangekondigde beperking, anders groen. Kenmerkring a17 / bx17, witte driehoek.

**Vereenvoudigd stopsein** – rood (stop) / geel (door). Gelijkgronds, 20° achterover, of
verhoogd op een mast. Bord M-F.9 / MD-F.9.

**Klein stopsein** – de afgeronde driehoek met drie maanwitte lampen op spoorhoogte. Twee
onderste lampen = stop; bovenste + rechtsonder = door, aan 40 km/u tot het volgende groot sein.
Bord M-F.8.

## Normaalspoor en tegenspoor

Een normaalspoorsein heeft zijn uitbouw rechts en brandt vast; een tegenspoorsein heeft hem
links, knippert, draagt het kenmerkbord MX en staat altijd aan de verre kant van het spoor
(rechts, bij links rijden). Met de bouwoptie "Regime" leg je het vast; op "Automatisch" is een
sein dat aan de verre kant gebouwd wordt een tegenspoorsein, aan de nabije kant een
normaalspoorsein. De modinstelling **Rijrichting** (links zoals in België, of rechts) bepaalt
welke kant de verre is. Zonder bovenpaneel stopt de mast achter de seinbak; met bovenpaneel zet de engine het bovenste stuk mast erbij.

Alle seinen rusten op rood, zoals in België. Een sein gaat open wanneer het spel een rijweg
vrijgeeft voor een naderende trein; vanaf dat sein zetten wij de volgende seinen op die rijweg
ook open, tot aan het eerste bezette blok en hoogstens 1,5 km ver. Zo zie je groen, groen,
dubbel geel, rood in plaats van overal dubbel geel. Staat er geen trein op weg naar een sein,
dan blijft het rood, en verwittigingsseinen tonen dan dubbel geel.

## Snelheid

De mod remt treinen af tot 40 km/u in drie gevallen: na een klein stopsein, na een sein met
doodspoor (tot aan de stootbok) en na rood + maanwit. Dat eindigt zodra de trein een volgend
groot sein passeert. Na groen-geel verticaal geldt 100 km/u, tot de trein een sein passeert dat
groen toont. Alle andere seinbeelden zijn beeld; de seinwerking van het spel blijft de baas.

Of een sectie kort is, hangt af van de snelheid van het spoor: korter dan 2,5 m per km/u
(160 km/u → 400 m, 100 km/u → 250 m, 40 km/u → 100 m).

## Installeren en bijwerken

Abonneer op de Mod Hub, of zet de map `brs_belgian_signals` in `...\3493540\local\staging_area\`.
Verwijder de seinen vóór je de mod uitzet, anders blijven de brandende lampen staan.

## Als er iets niet klopt

Stuur `stdout.txt` door; alle regels van de mod beginnen met `BRS`. Per sein staat er één keer
`signal N: regime TS (built on the right)`. Met `local DEBUG = true` bovenaan in
`content/game_mechanics/brs_engine/brs_engine.script.lua` wordt elke seinwissel gelogd.

## Met dank aan Alex

Een bijzondere dankjewel aan Alex, die alle seinbeelden, regimes, kenmerkborden en
uitzonderingen uit de Belgische reglementering heeft uitgezocht, uitgelegd en nagekeken, met
foto's en geduld. Zonder zijn kennis van de echte seinen was deze mod lang niet zo juist geworden.

Bijhorende mods: Belgische snelheidsborden (`brs_belgian_speedboards`), Belgische bovenleiding
(`brs_belgian_catenary`).
