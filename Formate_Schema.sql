-- ---------------------------------------------------------------------------
--  Formate und Maße — Erweiterung des Datenbankschemas (Entwurf 04.10.2026)
--
--  Einspielen im Supabase-SQL-Editor („SQL Editor" -> „New query"), einmalig.
--  Ändert keine bestehenden Daten: eine neue Tabelle und eine neue Spalte an
--  „titel" mit leerem Standardwert. Mehrfaches Ausführen schadet nicht.
-- ---------------------------------------------------------------------------

-- Welcher Formatsatz gilt für den Titel? Leer heißt: der erste Formatsatz des
-- Jahrgangs („Zeitschrift 210 × 279"). Umgestellt werden nur die Zeitungen.
-- Text statt Verweis, wie titel.fachbereich: so überlebt die Angabe das
-- Übernehmen in den nächsten Jahrgang.
alter table titel
  add column if not exists formatsatz text not null default '';

-- Eine Zeile je Eintrag im Fenster „Formate und Maße":
--   art 'standard' = die Standardformate eines Formatsatzes (eine je Satz),
--   art 'sonder'   = eine Sonderwerbeform.
-- „titel" leer = der Standard; sonst die Abweichung für genau diesen Titel
-- (Name wie in titel.name), wie fachbereich bei den Rabattstaffeln.
-- „preisformate" nennt die Formatnamen aus den Preisen, zu denen das
-- Datenblatt gehört (z. B. {„Banderole (umlaufend)"}). Datenblätter gibt es nur
-- für Titel, die eine dieser Zeilen mit Preis führen.
-- „inhalt" hält Beschreibung, Maßzeilen, Hinweis und die Abbildung (als
-- verkleinertes Bild, höchstens rund 300 KB), bei den Standardformaten
-- Heftformat, Beschnitt und die Tabelle mit Satzspiegel und Anschnitt.
create table if not exists format (
  id           uuid        primary key default gen_random_uuid(),
  jahr         text        not null references jahrgang(jahr) on delete cascade,
  satz         text        not null,
  art          text        not null check (art in ('standard', 'sonder')),
  reihenfolge  integer     not null default 0,
  name         text        not null default '',
  titel        text        not null default '',
  preisformate text[]      not null default '{}',
  inhalt       jsonb       not null default '{}',
  geaendert_am timestamptz not null default now(),
  unique (jahr, satz, art, name, titel)
);

-- Lesen offen, Schreiben nur für Konten in „berechtigt" — wie alle Tabellen.
alter table format enable row level security;
drop policy if exists format_lesen_offen on format;
drop policy if exists format_schreiben_freigegeben on format;
create policy format_lesen_offen on format for select to anon, authenticated
  using (true);
create policy format_schreiben_freigegeben on format for all to authenticated
  using (public.ist_berechtigt())
  with check (public.ist_berechtigt());

drop trigger if exists format_geaendert on format;
create trigger format_geaendert before update on format
  for each row execute function setze_geaendert_am();

-- Der „Stand" in den Werkzeugen soll auch eine Änderung an Formaten und Maßen
-- zeigen. Die Sicht nimmt deshalb die neue Tabelle mit in den Vergleich.
create or replace view stand as
select greatest(
  coalesce((select max(geaendert_am) from titel),   '1970-01-01'::timestamptz),
  coalesce((select max(geaendert_am) from preis),   '1970-01-01'::timestamptz),
  coalesce((select max(geaendert_am) from termin),  '1970-01-01'::timestamptz),
  coalesce((select max(geaendert_am) from staffel), '1970-01-01'::timestamptz),
  coalesce((select max(geaendert_am) from format),  '1970-01-01'::timestamptz)
) as geaendert_am;
