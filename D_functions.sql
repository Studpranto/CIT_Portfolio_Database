-- D_functions.sql
-- The database API (Section 1-D): functions and procedures used by the backend.
-- Re-runnable: every object is dropped or replaced.

\set ON_ERROR_STOP on
BEGIN;

------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------

-- Turns user text into a LIKE pattern that matches it as a literal substring.
CREATE OR REPLACE FUNCTION like_pattern(p_text text) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
  SELECT '%' || replace(replace(replace(p_text, '\', '\\'), '%', '\%'), '_', '\_') || '%'
$$;

-- Lower-cases, trims and de-duplicates keywords; empty words are dropped.
CREATE OR REPLACE FUNCTION normalize_words(p_words text[]) RETURNS text[]
LANGUAGE sql IMMUTABLE AS $$
  SELECT coalesce(array_agg(DISTINCT lower(trim(w))), '{}')
  FROM unnest(p_words) AS w
  WHERE trim(w) <> ''
$$;

-- Records a search for a user. Anonymous searches (p_user_id NULL) are not recorded.
CREATE OR REPLACE FUNCTION log_search(p_user_id integer, p_type text, p_query text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO search_history (user_id, search_type, query)
  SELECT p_user_id, p_type, p_query
  WHERE p_user_id IS NOT NULL
$$;

------------------------------------------------------------------------------------------
-- 1-D.1 Framework: users and bookmarks
------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION create_user(p_username text, p_email text, p_password_hash text)
RETURNS integer LANGUAGE sql AS $$
  INSERT INTO app_user (username, email, password_hash)
  VALUES (p_username, lower(p_email), p_password_hash)
  RETURNING user_id
$$;

-- NULL arguments leave the value unchanged. Returns false when the user does not exist.
CREATE OR REPLACE FUNCTION update_user(p_user_id integer, p_email text, p_password_hash text)
RETURNS boolean LANGUAGE sql AS $$
  WITH u AS (
    UPDATE app_user
    SET email = coalesce(lower(p_email), email),
        password_hash = coalesce(p_password_hash, password_hash)
    WHERE user_id = p_user_id
    RETURNING 1
  )
  SELECT EXISTS (SELECT 1 FROM u)
$$;

-- Both return the new bookmark id; a second bookmark of the same target violates UNIQUE.
CREATE OR REPLACE FUNCTION bookmark_title(p_user_id integer, p_tconst varchar, p_note text DEFAULT NULL)
RETURNS integer LANGUAGE sql AS $$
  INSERT INTO bookmark (user_id, tconst, note) VALUES (p_user_id, p_tconst, p_note)
  RETURNING bookmark_id
$$;

CREATE OR REPLACE FUNCTION bookmark_name(p_user_id integer, p_nconst varchar, p_note text DEFAULT NULL)
RETURNS integer LANGUAGE sql AS $$
  INSERT INTO bookmark (user_id, nconst, note) VALUES (p_user_id, p_nconst, p_note)
  RETURNING bookmark_id
$$;

CREATE OR REPLACE FUNCTION update_bookmark_note(p_user_id integer, p_bookmark_id integer, p_note text)
RETURNS boolean LANGUAGE sql AS $$
  WITH u AS (
    UPDATE bookmark SET note = p_note
    WHERE bookmark_id = p_bookmark_id AND user_id = p_user_id
    RETURNING 1
  )
  SELECT EXISTS (SELECT 1 FROM u)
$$;

CREATE OR REPLACE FUNCTION delete_bookmark(p_user_id integer, p_bookmark_id integer)
RETURNS boolean LANGUAGE sql AS $$
  WITH d AS (
    DELETE FROM bookmark WHERE bookmark_id = p_bookmark_id AND user_id = p_user_id RETURNING 1
  )
  SELECT EXISTS (SELECT 1 FROM d)
$$;

------------------------------------------------------------------------------------------
-- 1-D.2 Simple search
------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION string_search(p_user_id integer, p_s text)
RETURNS TABLE (tconst varchar, primary_title text) LANGUAGE sql AS $$
  SELECT log_search(p_user_id, 'string', p_s);
  SELECT t.tconst, t.primary_title
  FROM title t
  WHERE t.primary_title ILIKE like_pattern(p_s) OR t.plot ILIKE like_pattern(p_s)
  ORDER BY t.num_votes DESC, t.tconst
$$;

------------------------------------------------------------------------------------------
-- 1-D.3 Title rating
------------------------------------------------------------------------------------------

-- A first vote adds to the average; a repeated vote by the same user replaces the old one.
CREATE OR REPLACE FUNCTION rate(p_user_id integer, p_tconst varchar, p_rating integer)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_avg numeric;
  v_n   integer;
  v_old smallint;
BEGIN
  IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 10 THEN
    RAISE EXCEPTION 'rating must be an integer between 1 and 10' USING ERRCODE = '22023';
  END IF;

  SELECT t.average_rating, t.num_votes INTO v_avg, v_n
  FROM title t WHERE t.tconst = p_tconst FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'title does not exist' USING ERRCODE = 'P0002';
  END IF;

  SELECT r.rating INTO v_old
  FROM rating_history r WHERE r.user_id = p_user_id AND r.tconst = p_tconst;

  IF v_old IS NULL THEN
    UPDATE title
    SET average_rating = (coalesce(v_avg, 0) * v_n + p_rating) / (v_n + 1),
        num_votes = v_n + 1
    WHERE title.tconst = p_tconst;
    INSERT INTO rating_history (user_id, tconst, rating) VALUES (p_user_id, p_tconst, p_rating);
  ELSE
    UPDATE title
    SET average_rating = (coalesce(v_avg, 0) * v_n - v_old + p_rating) / v_n
    WHERE title.tconst = p_tconst;
    UPDATE rating_history SET rating = p_rating, rated_at = now()
    WHERE rating_history.user_id = p_user_id AND rating_history.tconst = p_tconst;
  END IF;
END
$$;

-- Withdraws a user's vote and recalculates the average. Returns false if there was no vote.
CREATE OR REPLACE FUNCTION unrate(p_user_id integer, p_tconst varchar)
RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
  v_avg numeric;
  v_n   integer;
  v_old smallint;
BEGIN
  SELECT t.average_rating, t.num_votes INTO v_avg, v_n
  FROM title t WHERE t.tconst = p_tconst FOR UPDATE;

  DELETE FROM rating_history r
  WHERE r.user_id = p_user_id AND r.tconst = p_tconst
  RETURNING r.rating INTO v_old;

  IF v_old IS NULL THEN
    RETURN false;
  END IF;

  IF v_n <= 1 THEN
    UPDATE title SET average_rating = NULL, num_votes = 0 WHERE title.tconst = p_tconst;
  ELSE
    UPDATE title
    SET average_rating = (v_avg * v_n - v_old) / (v_n - 1), num_votes = v_n - 1
    WHERE title.tconst = p_tconst;
  END IF;
  RETURN true;
END
$$;

------------------------------------------------------------------------------------------
-- 1-D.4 Structured string search
------------------------------------------------------------------------------------------

-- Empty or NULL parameters match everything.
CREATE OR REPLACE FUNCTION structured_string_search(p_user_id integer, p_title text, p_plot text,
                                                    p_character text, p_name text)
RETURNS TABLE (tconst varchar, primary_title text) LANGUAGE sql AS $$
  SELECT log_search(p_user_id, 'structured',
                    concat_ws('; ', 'title=' || nullif(trim(p_title), ''),
                                    'plot=' || nullif(trim(p_plot), ''),
                                    'character=' || nullif(trim(p_character), ''),
                                    'name=' || nullif(trim(p_name), '')));
  SELECT t.tconst, t.primary_title
  FROM title t
  WHERE (nullif(trim(p_title), '') IS NULL OR t.primary_title ILIKE like_pattern(trim(p_title)))
    AND (nullif(trim(p_plot), '') IS NULL OR t.plot ILIKE like_pattern(trim(p_plot)))
    AND (nullif(trim(p_character), '') IS NULL OR EXISTS (
          SELECT 1 FROM title_character c
          WHERE c.tconst = t.tconst AND c.character_name ILIKE like_pattern(trim(p_character))))
    AND (nullif(trim(p_name), '') IS NULL OR EXISTS (
          SELECT 1 FROM principal p JOIN person n ON n.nconst = p.nconst
          WHERE p.tconst = t.tconst AND n.primary_name ILIKE like_pattern(trim(p_name))))
  ORDER BY t.num_votes DESC, t.tconst
$$;

------------------------------------------------------------------------------------------
-- 1-D.5 Finding names
------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION find_names(p_user_id integer, p_s text)
RETURNS TABLE (nconst varchar, primary_name text, name_rating numeric) LANGUAGE sql AS $$
  SELECT log_search(p_user_id, 'names', p_s);
  SELECT n.nconst, n.primary_name, n.name_rating
  FROM person n
  WHERE n.primary_name ILIKE like_pattern(p_s)
  ORDER BY n.name_rating DESC NULLS LAST, n.primary_name, n.nconst
$$;

-- Names of people who played a character whose name contains p_character.
CREATE OR REPLACE FUNCTION find_names_by_character(p_user_id integer, p_character text)
RETURNS TABLE (nconst varchar, primary_name text, name_rating numeric) LANGUAGE sql AS $$
  SELECT log_search(p_user_id, 'names_by_character', p_character);
  SELECT DISTINCT n.nconst, n.primary_name, n.name_rating
  FROM title_character c
  JOIN principal p ON p.tconst = c.tconst AND p.ordering = c.ordering
  JOIN person n ON n.nconst = p.nconst
  WHERE c.character_name ILIKE like_pattern(p_character)
  ORDER BY n.name_rating DESC NULLS LAST, n.primary_name
$$;

------------------------------------------------------------------------------------------
-- Views used by 1-D.6 – 1-D.8
------------------------------------------------------------------------------------------

DROP VIEW IF EXISTS actor_role, title_person;

CREATE VIEW title_person AS
SELECT p.tconst, t.primary_title, p.ordering, p.nconst, n.primary_name, p.category, n.name_rating
FROM principal p
JOIN title t ON t.tconst = p.tconst
JOIN person n ON n.nconst = p.nconst;

CREATE VIEW actor_role AS
SELECT * FROM title_person WHERE category IN ('actor', 'actress', 'self');

------------------------------------------------------------------------------------------
-- 1-D.6 Finding co-players
------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION coplayers_by_nconst(p_nconst varchar)
RETURNS TABLE (nconst varchar, primary_name text, frequency integer) LANGUAGE sql STABLE AS $$
  SELECT o.nconst, o.primary_name, count(DISTINCT o.tconst)::integer
  FROM actor_role a
  JOIN actor_role o ON o.tconst = a.tconst AND o.nconst <> a.nconst
  WHERE a.nconst = p_nconst
  GROUP BY o.nconst, o.primary_name
  ORDER BY 3 DESC, 2
$$;

-- By name, as the requirement states. If several people share the name, all are used.
CREATE OR REPLACE FUNCTION find_coplayers(p_actor_name text)
RETURNS TABLE (nconst varchar, primary_name text, frequency integer) LANGUAGE sql STABLE AS $$
  SELECT o.nconst, o.primary_name, count(DISTINCT o.tconst)::integer
  FROM actor_role a
  JOIN actor_role o ON o.tconst = a.tconst AND o.nconst <> a.nconst
  WHERE lower(a.primary_name) = lower(p_actor_name) AND o.nconst NOT IN (
    SELECT n.nconst FROM person n WHERE lower(n.primary_name) = lower(p_actor_name))
  GROUP BY o.nconst, o.primary_name
  ORDER BY 3 DESC, 2
$$;

------------------------------------------------------------------------------------------
-- 1-D.7 Name rating: weighted average of title ratings, weighted by number of votes
------------------------------------------------------------------------------------------

CREATE OR REPLACE PROCEDURE compute_name_ratings()
LANGUAGE sql AS $$
  UPDATE person SET name_rating = NULL WHERE name_rating IS NOT NULL;
  UPDATE person p SET name_rating = s.rating
  FROM (
    SELECT pr.nconst, round(sum(t.average_rating * t.num_votes) / sum(t.num_votes), 2) AS rating
    FROM (SELECT DISTINCT tconst, nconst FROM principal) pr
    JOIN title t ON t.tconst = pr.tconst
    WHERE t.num_votes > 0 AND t.average_rating IS NOT NULL
    GROUP BY pr.nconst
  ) s
  WHERE p.nconst = s.nconst;
$$;

------------------------------------------------------------------------------------------
-- 1-D.8 Popular actors
------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION popular_actors(p_tconst varchar)
RETURNS TABLE (nconst varchar, primary_name text, name_rating numeric) LANGUAGE sql STABLE AS $$
  SELECT a.nconst, a.primary_name, a.name_rating
  FROM actor_role a
  WHERE a.tconst = p_tconst
  GROUP BY a.nconst, a.primary_name, a.name_rating
  ORDER BY a.name_rating DESC NULLS LAST, min(a.ordering)
$$;

CREATE OR REPLACE FUNCTION popular_coplayers(p_nconst varchar)
RETURNS TABLE (nconst varchar, primary_name text, name_rating numeric, frequency integer)
LANGUAGE sql STABLE AS $$
  SELECT c.nconst, c.primary_name, n.name_rating, c.frequency
  FROM coplayers_by_nconst(p_nconst) c
  JOIN person n ON n.nconst = c.nconst
  ORDER BY n.name_rating DESC NULLS LAST, c.frequency DESC, c.primary_name
$$;

------------------------------------------------------------------------------------------
-- 1-D.9 Similar movies: shared genres count 1 each, shared people (cast or crew) 2 each
------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION similar_movies(p_tconst varchar)
RETURNS TABLE (tconst varchar, primary_title text, score integer) LANGUAGE sql STABLE AS $$
  WITH g AS (
    SELECT genre_id FROM title_genre WHERE title_genre.tconst = p_tconst
  ), pp AS (
    SELECT nconst FROM principal WHERE principal.tconst = p_tconst
    UNION SELECT nconst FROM crew WHERE crew.tconst = p_tconst
  ), gs AS (
    SELECT tg.tconst, count(*)::integer AS n
    FROM title_genre tg JOIN g ON g.genre_id = tg.genre_id
    WHERE tg.tconst <> p_tconst
    GROUP BY tg.tconst
  ), ps AS (
    SELECT x.tconst, count(DISTINCT x.nconst)::integer AS n
    FROM (SELECT pr.tconst, pr.nconst FROM principal pr JOIN pp ON pp.nconst = pr.nconst
          UNION ALL
          SELECT c.tconst, c.nconst FROM crew c JOIN pp ON pp.nconst = c.nconst) x
    WHERE x.tconst <> p_tconst
    GROUP BY x.tconst
  ), candidates AS (
    SELECT gs.tconst FROM gs UNION SELECT ps.tconst FROM ps
  )
  SELECT t.tconst, t.primary_title, (coalesce(gs.n, 0) + 2 * coalesce(ps.n, 0))::integer AS score
  FROM candidates c
  JOIN title t ON t.tconst = c.tconst
  LEFT JOIN gs ON gs.tconst = c.tconst
  LEFT JOIN ps ON ps.tconst = c.tconst
  ORDER BY score DESC, t.num_votes DESC, t.tconst
$$;

------------------------------------------------------------------------------------------
-- 1-D.10 Frequent person words (p_limit NULL = no limit)
------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION person_words_by_nconst(p_nconst varchar, p_limit integer DEFAULT 10)
RETURNS TABLE (word text, frequency integer) LANGUAGE sql STABLE AS $$
  SELECT w.word, count(*)::integer
  FROM word_index w
  WHERE w.tconst IN (SELECT pr.tconst FROM principal pr WHERE pr.nconst = p_nconst
                     UNION SELECT c.tconst FROM crew c WHERE c.nconst = p_nconst)
  GROUP BY w.word
  ORDER BY 2 DESC, 1
  LIMIT p_limit
$$;

CREATE OR REPLACE FUNCTION person_words(p_name text, p_limit integer DEFAULT 10)
RETURNS TABLE (word text, frequency integer) LANGUAGE sql STABLE AS $$
  SELECT w.word, count(*)::integer
  FROM word_index w
  WHERE w.tconst IN (SELECT pr.tconst FROM principal pr JOIN person n ON n.nconst = pr.nconst
                     WHERE lower(n.primary_name) = lower(p_name)
                     UNION
                     SELECT c.tconst FROM crew c JOIN person n ON n.nconst = c.nconst
                     WHERE lower(n.primary_name) = lower(p_name))
  GROUP BY w.word
  ORDER BY 2 DESC, 1
  LIMIT p_limit
$$;

------------------------------------------------------------------------------------------
-- 1-D.11 Exact-match querying: titles indexed by every keyword
------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION exact_match_query(p_user_id integer, VARIADIC p_words text[])
RETURNS TABLE (tconst varchar, primary_title text) LANGUAGE sql AS $$
  SELECT log_search(p_user_id, 'exact', array_to_string(normalize_words(p_words), ' '));
  SELECT t.tconst, t.primary_title
  FROM title t
  WHERE cardinality(normalize_words(p_words)) > 0
    AND t.tconst IN (
      SELECT w.tconst FROM word_index w
      WHERE w.word = ANY (normalize_words(p_words))
      GROUP BY w.tconst
      HAVING count(DISTINCT w.word) = cardinality(normalize_words(p_words)))
  ORDER BY t.num_votes DESC, t.tconst
$$;

------------------------------------------------------------------------------------------
-- 1-D.12 Best-match querying: rank = number of keywords matched
------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION best_match_query(p_user_id integer, VARIADIC p_words text[])
RETURNS TABLE (tconst varchar, primary_title text, rank integer) LANGUAGE sql AS $$
  SELECT log_search(p_user_id, 'best', array_to_string(normalize_words(p_words), ' '));
  SELECT t.tconst, t.primary_title, m.rank
  FROM (SELECT w.tconst, count(DISTINCT w.word)::integer AS rank
        FROM word_index w
        WHERE w.word = ANY (normalize_words(p_words))
        GROUP BY w.tconst) m
  JOIN title t ON t.tconst = m.tconst
  ORDER BY m.rank DESC, t.num_votes DESC, t.tconst
$$;

------------------------------------------------------------------------------------------
-- 1-D.13 Word-to-words querying: words that occur most often in the matching titles.
-- Only the 1000 best-matching titles are used (most keywords matched, then most votes).
-- A very common keyword would otherwise make the function count every word of almost
-- every title (13 s on a full-size test database instead of well under a second).
------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION word_to_words_query(p_user_id integer, VARIADIC p_words text[])
RETURNS TABLE (word text, frequency integer) LANGUAGE sql AS $$
  SELECT log_search(p_user_id, 'words', array_to_string(normalize_words(p_words), ' '));
  WITH matched AS (
    SELECT m.tconst
    FROM word_index m
    JOIN title t ON t.tconst = m.tconst
    WHERE m.word = ANY (normalize_words(p_words))
    GROUP BY m.tconst, t.num_votes
    ORDER BY count(DISTINCT m.word) DESC, t.num_votes DESC, m.tconst
    LIMIT 1000
  )
  SELECT w.word, count(*)::integer
  FROM matched
  JOIN word_index w ON w.tconst = matched.tconst
  WHERE w.word <> ALL (normalize_words(p_words))
  GROUP BY w.word
  ORDER BY 2 DESC, 1
$$;

------------------------------------------------------------------------------------------
-- 1-D.14 Weighted index (TF-IDF) and weighted querying
--   tf  = fields of the title the word occurs in / all (word, field) entries of the title
--   idf = ln(number of indexed titles / number of titles containing the word)
------------------------------------------------------------------------------------------

DROP TABLE IF EXISTS word_weight;
CREATE TABLE word_weight (
  word   text             NOT NULL,
  tconst varchar(10)      NOT NULL REFERENCES title ON DELETE CASCADE,
  weight double precision NOT NULL,
  PRIMARY KEY (word, tconst)
);

CREATE OR REPLACE PROCEDURE rebuild_word_weight()
LANGUAGE sql AS $$
  TRUNCATE word_weight;
  INSERT INTO word_weight (word, tconst, weight)
  WITH tf AS (
    SELECT word, tconst, count(*)::double precision AS c FROM word_index GROUP BY word, tconst
  ), len AS (
    SELECT tconst, sum(c) AS total FROM tf GROUP BY tconst
  ), df AS (
    SELECT word, count(*)::double precision AS d FROM tf GROUP BY word
  ), n AS (
    SELECT count(DISTINCT tconst)::double precision AS n FROM tf
  )
  SELECT tf.word, tf.tconst, (tf.c / len.total) * ln(n.n / df.d)
  FROM tf
  JOIN len ON len.tconst = tf.tconst
  JOIN df ON df.word = tf.word
  CROSS JOIN n;
$$;

CREATE OR REPLACE FUNCTION weighted_query(p_user_id integer, VARIADIC p_words text[])
RETURNS TABLE (tconst varchar, primary_title text, score double precision) LANGUAGE sql AS $$
  SELECT log_search(p_user_id, 'weighted', array_to_string(normalize_words(p_words), ' '));
  SELECT t.tconst, t.primary_title, s.score
  FROM (SELECT ww.tconst, sum(ww.weight) AS score
        FROM word_weight ww
        WHERE ww.word = ANY (normalize_words(p_words))
        GROUP BY ww.tconst) s
  JOIN title t ON t.tconst = s.tconst
  ORDER BY s.score DESC, t.num_votes DESC, t.tconst
$$;

-- Fill the derived data.
CALL compute_name_ratings();
CALL rebuild_word_weight();

COMMIT;
