-- F_test.sql
-- Calls every function of D_functions.sql (Section 1-F). Data-changing calls show the state
-- before and after. Everything runs in one transaction that is rolled back, so the script
-- can be run again and again.
-- Output file: psql -X -a -d movie_mvp -f F_test.sql > F_test_output.txt
-- The examples use titles and people that exist in both the sample data and the real IMDB data.

\set ON_ERROR_STOP on
\pset pager off
BEGIN;

\echo '=== 1-D.1 Users'
SELECT create_user('f_test_user', 'F_Test@Example.com', 'not-a-real-hash') AS uid \gset
SELECT user_id, username, email FROM app_user WHERE user_id = :uid;
SELECT update_user(:uid, 'f_test_new@example.com', NULL) AS updated;
SELECT user_id, username, email FROM app_user WHERE user_id = :uid;

\echo '=== 1-D.1 Bookmarks (before: none)'
SELECT count(*) AS bookmarks_before FROM bookmark WHERE user_id = :uid;
SELECT bookmark_title(:uid, 'tt1375666', 'Watch again') AS bid \gset
SELECT bookmark_name(:uid, 'nm0000158') AS bookmark_id;
SELECT update_bookmark_note(:uid, :bid, 'Changed note') AS note_updated;
SELECT bookmark_id, tconst, nconst, note FROM bookmark WHERE user_id = :uid ORDER BY bookmark_id;
SELECT delete_bookmark(:uid, :bid) AS deleted;
SELECT bookmark_id, tconst, nconst, note FROM bookmark WHERE user_id = :uid ORDER BY bookmark_id;

\echo '=== 1-D.2 string_search(''batman'')'
SELECT * FROM string_search(:uid, 'batman');

\echo '=== 1-D.3 rate: before'
SELECT tconst, round(average_rating, 6) AS average_rating, num_votes FROM title WHERE tconst = 'tt0468569';
SELECT rate(:uid, 'tt0468569', 10);
\echo '--- after first vote (10)'
SELECT tconst, round(average_rating, 6) AS average_rating, num_votes FROM title WHERE tconst = 'tt0468569';
SELECT rate(:uid, 'tt0468569', 1);
\echo '--- after the same user votes again (1): vote replaced, num_votes unchanged'
SELECT tconst, round(average_rating, 6) AS average_rating, num_votes FROM title WHERE tconst = 'tt0468569';
SELECT * FROM rating_history WHERE user_id = :uid;
SELECT unrate(:uid, 'tt0468569') AS withdrawn;
\echo '--- after withdrawing the vote: back to the original values'
SELECT tconst, round(average_rating, 6) AS average_rating, num_votes FROM title WHERE tconst = 'tt0468569';
\echo '--- a rating outside 1..10 is rejected'
DO $$
BEGIN
  PERFORM rate((SELECT user_id FROM app_user WHERE username = 'f_test_user'), 'tt0468569', 11);
EXCEPTION WHEN invalid_parameter_value THEN
  RAISE NOTICE 'rejected: %', SQLERRM;
END
$$;

\echo '=== 1-D.4 structured_string_search(title=dark, character=gordon, name=bale)'
SELECT * FROM structured_string_search(:uid, 'dark', NULL, 'gordon', 'bale');

\echo '=== 1-D.5 find_names(''nolan'') and find_names_by_character(''bruce'')'
SELECT * FROM find_names(:uid, 'nolan');
SELECT * FROM find_names_by_character(:uid, 'bruce');

\echo '=== 1-D.6 find_coplayers(''Tom Hanks'')'
SELECT * FROM find_coplayers('Tom Hanks');
SELECT * FROM coplayers_by_nconst('nm0000288');

\echo '=== 1-D.7 name ratings (top 5)'
SELECT nconst, primary_name, name_rating FROM person ORDER BY name_rating DESC NULLS LAST LIMIT 5;

\echo '=== 1-D.8 popular_actors(The Dark Knight) and popular_coplayers(Leonardo DiCaprio)'
SELECT * FROM popular_actors('tt0468569');
SELECT * FROM popular_coplayers('nm0000138');

\echo '=== 1-D.9 similar_movies(The Dark Knight)'
SELECT * FROM similar_movies('tt0468569') LIMIT 5;

\echo '=== 1-D.10 person_words(''Christopher Nolan'', 8)'
SELECT * FROM person_words('Christopher Nolan', 8);

\echo '=== 1-D.11 exact_match_query(''bruce'', ''wayne'')'
SELECT * FROM exact_match_query(:uid, 'bruce', 'wayne');

\echo '=== 1-D.12 best_match_query(''gotham'', ''joker'', ''space'')'
SELECT * FROM best_match_query(:uid, 'gotham', 'joker', 'space');

\echo '=== 1-D.13 word_to_words_query(''batman'')'
SELECT * FROM word_to_words_query(:uid, 'batman') LIMIT 10;

\echo '=== 1-D.14 weighted_query(''gotham'', ''city'', ''dream'')'
SELECT tconst, primary_title, round(score::numeric, 4) AS score
FROM weighted_query(:uid, 'gotham', 'city', 'dream');

\echo '=== Search history written as a side effect of the searches above'
SELECT search_type, query FROM search_history WHERE user_id = :uid ORDER BY search_id;

ROLLBACK;
