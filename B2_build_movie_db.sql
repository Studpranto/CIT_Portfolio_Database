-- B2_build_movie_db.sql
-- Builds the Movie Data Model from the imported source tables, then removes the source tables.
-- Re-runnable: re-import the source data (or run A0_sample_source_data.sql), then run this file.

\set ON_ERROR_STOP on
BEGIN;

DROP TABLE IF EXISTS word_index, title_character, crew, principal, known_for,
                     person_profession, person, title_genre, genre, title CASCADE;

-- Title: one row per title; plot and poster come from omdb_data, ratings from title_ratings.
CREATE TABLE title (
  tconst          varchar(10) PRIMARY KEY,
  title_type      varchar(20) NOT NULL,
  primary_title   text        NOT NULL,
  original_title  text,
  is_adult        boolean     NOT NULL DEFAULT false,
  start_year      smallint,
  end_year        smallint,
  runtime_minutes integer,
  plot            text,
  poster          text,
  average_rating  numeric,                 -- kept unrounded so local votes change it
  num_votes       integer     NOT NULL DEFAULT 0 CHECK (num_votes >= 0)
);

INSERT INTO title (tconst, title_type, primary_title, original_title, is_adult, start_year,
                   end_year, runtime_minutes, plot, poster, average_rating, num_votes)
SELECT b.tconst, b.titletype, b.primarytitle, b.originaltitle, coalesce(b.isadult, false),
       nullif(trim(b.startyear::text), '')::smallint,
       nullif(trim(b.endyear::text), '')::smallint,
       b.runtimeminutes,
       nullif(nullif(trim(o.plot), ''), 'N/A'),
       nullif(nullif(trim(o.poster), ''), 'N/A'),
       r.averagerating,
       coalesce(r.numvotes, 0)
FROM title_basics b
LEFT JOIN omdb_data o ON o.tconst = b.tconst
LEFT JOIN title_ratings r ON r.tconst = b.tconst;

-- Genres: the comma separated list becomes a lookup table and a relationship table.
CREATE TABLE genre (
  genre_id smallint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name     varchar(50) NOT NULL UNIQUE
);
INSERT INTO genre (name)
SELECT DISTINCT trim(g.name)
FROM title_basics b CROSS JOIN LATERAL unnest(string_to_array(b.genres, ',')) AS g(name)
WHERE trim(g.name) <> ''
ORDER BY 1;

CREATE TABLE title_genre (
  tconst   varchar(10) NOT NULL REFERENCES title ON DELETE CASCADE,
  genre_id smallint    NOT NULL REFERENCES genre,
  PRIMARY KEY (tconst, genre_id)
);
INSERT INTO title_genre (tconst, genre_id)
SELECT DISTINCT b.tconst, ge.genre_id
FROM title_basics b
CROSS JOIN LATERAL unnest(string_to_array(b.genres, ',')) AS g(name)
JOIN genre ge ON ge.name = trim(g.name)
JOIN title t ON t.tconst = b.tconst;

-- Person and the multi-valued attributes of name_basics.
CREATE TABLE person (
  nconst       varchar(10) PRIMARY KEY,
  primary_name text        NOT NULL,
  birth_year   smallint,
  death_year   smallint,
  name_rating  numeric(4,2)                -- derived, see compute_name_ratings() in D
);
INSERT INTO person (nconst, primary_name, birth_year, death_year)
SELECT DISTINCT ON (nconst) nconst, primaryname,
       nullif(trim(birthyear::text), '')::smallint,
       nullif(trim(deathyear::text), '')::smallint
FROM name_basics
WHERE primaryname IS NOT NULL;

CREATE TABLE person_profession (
  nconst     varchar(10) NOT NULL REFERENCES person ON DELETE CASCADE,
  profession varchar(50) NOT NULL,
  PRIMARY KEY (nconst, profession)
);
INSERT INTO person_profession (nconst, profession)
SELECT DISTINCT n.nconst, trim(p.name)
FROM name_basics n
CROSS JOIN LATERAL unnest(string_to_array(n.primaryprofession, ',')) AS p(name)
JOIN person pe ON pe.nconst = n.nconst
WHERE trim(p.name) <> '';

CREATE TABLE known_for (
  nconst varchar(10) NOT NULL REFERENCES person ON DELETE CASCADE,
  tconst varchar(10) NOT NULL REFERENCES title  ON DELETE CASCADE,
  PRIMARY KEY (nconst, tconst)
);
INSERT INTO known_for (nconst, tconst)
SELECT DISTINCT n.nconst, t.tconst
FROM name_basics n
CROSS JOIN LATERAL unnest(string_to_array(n.knownfortitles, ',')) AS k(tconst)
JOIN person pe ON pe.nconst = n.nconst
JOIN title t ON t.tconst = trim(k.tconst);

-- Principals: who took part in a title, in billing order.
CREATE TABLE principal (
  tconst   varchar(10) NOT NULL REFERENCES title  ON DELETE CASCADE,
  ordering smallint    NOT NULL,
  nconst   varchar(10) NOT NULL REFERENCES person ON DELETE CASCADE,
  category varchar(50) NOT NULL,
  job      text,
  PRIMARY KEY (tconst, ordering)
);
INSERT INTO principal (tconst, ordering, nconst, category, job)
SELECT DISTINCT ON (p.tconst, p.ordering) p.tconst, p.ordering, p.nconst, p.category,
       nullif(nullif(trim(p.job), ''), '\N')
FROM title_principals p
JOIN title t ON t.tconst = p.tconst
JOIN person n ON n.nconst = p.nconst;

-- Characters are stored as a list in the source, either '["A","B"]' (sample data) or
-- "['A', 'B']" (the real IMDB dump; names containing an apostrophe use double quotes).
-- One row per character here.
CREATE TABLE title_character (
  tconst         varchar(10) NOT NULL,
  ordering       smallint    NOT NULL,
  character_name text        NOT NULL,
  PRIMARY KEY (tconst, ordering, character_name),
  FOREIGN KEY (tconst, ordering) REFERENCES principal ON DELETE CASCADE
);
INSERT INTO title_character (tconst, ordering, character_name)
SELECT DISTINCT p.tconst, p.ordering, coalesce(m.parts[1], m.parts[2])
FROM title_principals p
JOIN principal pr ON pr.tconst = p.tconst AND pr.ordering = p.ordering
CROSS JOIN LATERAL regexp_matches(p.characters, '"([^"]+)"|''([^'']+)''', 'g') AS m(parts)
WHERE p.characters IS NOT NULL;

-- Directors and writers from title_crew.
CREATE TABLE crew (
  tconst varchar(10) NOT NULL REFERENCES title  ON DELETE CASCADE,
  nconst varchar(10) NOT NULL REFERENCES person ON DELETE CASCADE,
  role   varchar(10) NOT NULL CHECK (role IN ('director', 'writer')),
  PRIMARY KEY (tconst, nconst, role)
);
INSERT INTO crew (tconst, nconst, role)
SELECT DISTINCT c.tconst, trim(x.nconst), r.role
FROM title_crew c
CROSS JOIN LATERAL (VALUES ('director', c.directors), ('writer', c.writers)) AS r(role, list)
CROSS JOIN LATERAL unnest(string_to_array(r.list, ',')) AS x(nconst)
JOIN title t ON t.tconst = c.tconst
JOIN person pe ON pe.nconst = trim(x.nconst);

-- Inverted index provided by the course (wi), kept with a primary key.
CREATE TABLE word_index (
  word   text        NOT NULL,
  tconst varchar(10) NOT NULL REFERENCES title ON DELETE CASCADE,
  field  char(1)     NOT NULL,
  lexeme text,
  PRIMARY KEY (word, tconst, field)
);
INSERT INTO word_index (word, tconst, field, lexeme)
SELECT DISTINCT ON (lower(w.word), w.tconst, w.field) lower(w.word), w.tconst, w.field, w.lexeme
FROM wi w
JOIN title t ON t.tconst = w.tconst
WHERE w.word IS NOT NULL AND w.field IS NOT NULL;

-- Remove the source tables (the IF EXISTS list also covers tables the sample does not have).
DROP TABLE IF EXISTS title_basics, title_ratings, title_principals, title_crew, name_basics,
                     omdb_data, wi, title_akas, title_episode CASCADE;

COMMIT;
