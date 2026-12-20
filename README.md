# Database – PostgreSQL

| File | Section | Content |
|---|---|---|
| `A0_sample_source_data.sql` | – | Small sample in the (assumed) course source layout. Development only |
| `B2_build_movie_db.sql` | 1-B.2 | Movie Data Model; copies the source tables, then drops them |
| `C2_build_framework_db.sql` | 1-C.2 | Users, bookmarks, rating history, search history |
| `D_functions.sql` | 1-D | All functions and procedures, the views and the TF-IDF index |
| `E_indexes.sql` | 1-E | Trigram and B-tree indexes |
| `G_app_role.sql` | 2-A.4 | `movie_app` role with only the privileges the backend needs |
| `F_test.sql` | 1-F | Calls every function, shows before/after; rolled back at the end |
| `run_all.sh` | – | Runs the files in order and writes `F_test_output.txt` |

```bash
APP_DB_PASSWORD='...' ./run_all.sh --sample   # database movie_mvp (MOVIE_DB to change it)
```

## Tables

- **Movie data:** `title`, `genre`, `title_genre`, `person`, `person_profession`, `known_for`,
  `principal`, `title_character`, `crew`, `word_index` (from `wi`), `word_weight` (TF-IDF).
- **Framework:** `app_user`, `bookmark` (a title *or* a person), `rating_history`,
  `search_history`.

## Functions (1-D)

| Requirement | Function |
|---|---|
| 1-D.1 | `create_user`, `update_user`, `bookmark_title`, `bookmark_name`, `update_bookmark_note`, `delete_bookmark` |
| 1-D.2 | `string_search(user_id, s)` |
| 1-D.3 | `rate(user_id, tconst, 1–10)`, `unrate(user_id, tconst)` |
| 1-D.4 | `structured_string_search(user_id, title, plot, character, name)` |
| 1-D.5 | `find_names(user_id, s)`, `find_names_by_character(user_id, s)` |
| 1-D.6 | `find_coplayers(name)`, `coplayers_by_nconst(nconst)` |
| 1-D.7 | `person.name_rating`, filled by `CALL compute_name_ratings()` |
| 1-D.8 | `popular_actors(tconst)`, `popular_coplayers(nconst)` |
| 1-D.9 | `similar_movies(tconst)` |
| 1-D.10 | `person_words(name, limit)`, `person_words_by_nconst(nconst, limit)` |
| 1-D.11 | `exact_match_query(user_id, VARIADIC words)` |
| 1-D.12 | `best_match_query(user_id, VARIADIC words)` |
| 1-D.13 | `word_to_words_query(user_id, VARIADIC words)` |
| 1-D.14 | `word_weight` table, `CALL rebuild_word_weight()`, `weighted_query(user_id, VARIADIC words)` |

Search functions take the user id first and write `search_history` as a side effect; with
`NULL` (anonymous) nothing is recorded.

After the IMDB ratings change in bulk, run `CALL compute_name_ratings();` and, after `word_index`
changes, `CALL rebuild_word_weight();` as the database owner.
