-- G_app_role.sql
-- The role the backend connects with (requirement 2-A.4): only the privileges it needs.
-- Run with: psql -v app_password='...' -f G_app_role.sql

\set ON_ERROR_STOP on

SELECT 'CREATE ROLE movie_app LOGIN'
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'movie_app') \gexec

ALTER ROLE movie_app WITH LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD :'app_password';
SELECT format('GRANT CONNECT ON DATABASE %I TO movie_app', current_database()) \gexec

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM movie_app;
GRANT USAGE ON SCHEMA public TO movie_app;

-- IMDB data is read-only for the application ...
GRANT SELECT ON title, genre, title_genre, person, person_profession, known_for, principal,
                title_character, crew, word_index, word_weight, title_person, actor_role
TO movie_app;
-- ... except the two rating columns that rate() and unrate() maintain.
GRANT UPDATE (average_rating, num_votes) ON title TO movie_app;

-- Framework data: full create, read, update and delete.
GRANT SELECT, INSERT, UPDATE, DELETE ON app_user, bookmark, rating_history, search_history
TO movie_app;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO movie_app;

-- Maintenance procedures are for the database owner only.
REVOKE EXECUTE ON PROCEDURE compute_name_ratings(), rebuild_word_weight() FROM PUBLIC;
