-- C2_build_framework_db.sql
-- Adds the Framework Model (users, bookmarks, ratings, search history) to the movie database.

\set ON_ERROR_STOP on
BEGIN;

DROP TABLE IF EXISTS search_history, rating_history, bookmark, app_user CASCADE;

CREATE TABLE app_user (
  user_id       integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  username      varchar(50)  NOT NULL UNIQUE,
  email         varchar(254) NOT NULL UNIQUE,
  password_hash text         NOT NULL,       -- bcrypt hash made by the backend
  created_at    timestamptz  NOT NULL DEFAULT now()
);

-- One table for both kinds of bookmark: exactly one of tconst / nconst is set.
CREATE TABLE bookmark (
  bookmark_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id     integer     NOT NULL REFERENCES app_user ON DELETE CASCADE,
  tconst      varchar(10) REFERENCES title  ON DELETE CASCADE,
  nconst      varchar(10) REFERENCES person ON DELETE CASCADE,
  note        text,
  created_at  timestamptz NOT NULL DEFAULT now(),
  CHECK ((tconst IS NULL) <> (nconst IS NULL)),
  UNIQUE (user_id, tconst),
  UNIQUE (user_id, nconst)
);

-- The user's current rating of each title; rated_at records when it was last changed.
CREATE TABLE rating_history (
  user_id  integer     NOT NULL REFERENCES app_user ON DELETE CASCADE,
  tconst   varchar(10) NOT NULL REFERENCES title    ON DELETE CASCADE,
  rating   smallint    NOT NULL CHECK (rating BETWEEN 1 AND 10),
  rated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, tconst)
);

CREATE TABLE search_history (
  search_id   integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id     integer     NOT NULL REFERENCES app_user ON DELETE CASCADE,
  search_type varchar(20) NOT NULL,
  query       text        NOT NULL,
  searched_at timestamptz NOT NULL DEFAULT now()
);

COMMIT;
