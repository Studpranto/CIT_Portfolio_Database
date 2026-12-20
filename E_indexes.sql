-- E_indexes.sql
-- Database indexes (Section 1-E). Primary keys and UNIQUE constraints already give B-tree
-- indexes on (tconst), (nconst), (word, tconst, field), (user_id, tconst) and so on.

\set ON_ERROR_STOP on

-- Substring search with ILIKE '%...%' cannot use a B-tree; trigram GIN indexes can.
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE INDEX IF NOT EXISTS title_primary_title_trgm ON title USING gin (primary_title gin_trgm_ops);
CREATE INDEX IF NOT EXISTS title_plot_trgm          ON title USING gin (plot gin_trgm_ops);
CREATE INDEX IF NOT EXISTS person_primary_name_trgm ON person USING gin (primary_name gin_trgm_ops);
CREATE INDEX IF NOT EXISTS title_character_trgm     ON title_character USING gin (character_name gin_trgm_ops);

-- Sorting: popular titles and highest rated people are listed first.
CREATE INDEX IF NOT EXISTS title_num_votes_idx      ON title (num_votes DESC, tconst);
CREATE INDEX IF NOT EXISTS person_name_rating_idx   ON person (name_rating DESC NULLS LAST);
CREATE INDEX IF NOT EXISTS person_lower_name_idx    ON person (lower(primary_name));

-- Reverse direction of relationship tables: "titles of a person", "titles of a genre".
CREATE INDEX IF NOT EXISTS principal_nconst_idx     ON principal (nconst, tconst);
CREATE INDEX IF NOT EXISTS crew_nconst_idx          ON crew (nconst, tconst);
CREATE INDEX IF NOT EXISTS title_genre_genre_idx    ON title_genre (genre_id, tconst);
CREATE INDEX IF NOT EXISTS known_for_tconst_idx     ON known_for (tconst);
CREATE INDEX IF NOT EXISTS word_index_tconst_idx    ON word_index (tconst, word);
CREATE INDEX IF NOT EXISTS word_weight_tconst_idx   ON word_weight (tconst);

-- Framework: a user's own lists, newest first.
CREATE INDEX IF NOT EXISTS bookmark_user_idx        ON bookmark (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS rating_history_user_idx  ON rating_history (user_id, rated_at DESC);
CREATE INDEX IF NOT EXISTS search_history_user_idx  ON search_history (user_id, searched_at DESC);

ANALYZE;
