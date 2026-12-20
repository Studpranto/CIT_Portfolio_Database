-- A0_sample_source_data.sql
-- A SMALL, HAND-MADE SAMPLE of the course source data, for development and tests only.
-- The table layout is ASSUMED to follow "CITP Project Portfolio Source Data" (Moodle).
-- When the real data is available, load it instead of this file and check that the
-- column names used in B2_build_movie_db.sql match it.
-- Ratings, vote counts and plots are approximate and written for this sample.

\set ON_ERROR_STOP on
BEGIN;

DROP TABLE IF EXISTS title_basics, title_ratings, title_principals, title_crew,
                     name_basics, omdb_data, wi CASCADE;

CREATE TABLE title_basics (
  tconst varchar(10), titletype varchar(20), primarytitle text, originaltitle text,
  isadult boolean, startyear varchar(4), endyear varchar(4), runtimeminutes integer,
  genres varchar(256)
);
CREATE TABLE title_ratings (tconst varchar(10), averagerating numeric(5,1), numvotes integer);
CREATE TABLE title_principals (
  tconst varchar(10), ordering integer, nconst varchar(10), category varchar(50),
  job text, characters text
);
CREATE TABLE title_crew (tconst varchar(10), directors text, writers text);
CREATE TABLE name_basics (
  nconst varchar(10), primaryname varchar(256), birthyear varchar(4), deathyear varchar(4),
  primaryprofession varchar(256), knownfortitles varchar(256)
);
CREATE TABLE omdb_data (tconst varchar(10), poster varchar(256), plot text);
CREATE TABLE wi (tconst varchar(10), word text, field char(1), lexeme text);

INSERT INTO title_basics VALUES
 ('tt0109830','movie','Forrest Gump','Forrest Gump',false,'1994',NULL,142,'Drama,Romance'),
 ('tt0120815','movie','Saving Private Ryan','Saving Private Ryan',false,'1998',NULL,169,'Drama,War'),
 ('tt0264464','movie','Catch Me If You Can','Catch Me If You Can',false,'2002',NULL,141,'Biography,Crime,Drama'),
 ('tt0108052','movie','Schindler''s List','Schindler''s List',false,'1993',NULL,195,'Biography,Drama,History'),
 ('tt1375666','movie','Inception','Inception',false,'2010',NULL,148,'Action,Adventure,Sci-Fi'),
 ('tt0468569','movie','The Dark Knight','The Dark Knight',false,'2008',NULL,152,'Action,Crime,Drama'),
 ('tt0372784','movie','Batman Begins','Batman Begins',false,'2005',NULL,140,'Action,Crime,Drama'),
 ('tt0816692','movie','Interstellar','Interstellar',false,'2014',NULL,169,'Adventure,Drama,Sci-Fi'),
 ('tt0133093','movie','The Matrix','The Matrix',false,'1999',NULL,136,'Action,Sci-Fi'),
 ('tt0120338','movie','Titanic','Titanic',false,'1997',NULL,194,'Drama,Romance'),
 ('tt0407887','movie','The Departed','The Departed',false,'2006',NULL,151,'Crime,Drama,Thriller'),
 ('tt1345836','movie','The Dark Knight Rises','The Dark Knight Rises',false,'2012',NULL,164,'Action,Drama');

INSERT INTO title_ratings VALUES
 ('tt0109830',8.8,2300000),('tt0120815',8.6,1500000),('tt0264464',8.1,1100000),
 ('tt0108052',9.0,1500000),('tt1375666',8.8,2600000),('tt0468569',9.0,2900000),
 ('tt0372784',8.2,1600000),('tt0816692',8.7,2200000),('tt0133093',8.7,2100000),
 ('tt0120338',7.9,1300000),('tt0407887',8.5,1500000),('tt1345836',8.4,1900000);

INSERT INTO omdb_data VALUES
 ('tt0109830','N/A','A kind man from Alabama with a low IQ witnesses and influences several historic events in America while he waits to be reunited with his childhood sweetheart.'),
 ('tt0120815','N/A','During the Normandy invasion of World War II, a group of soldiers crosses enemy lines to find a paratrooper whose brothers have been killed in action.'),
 ('tt0264464','N/A','A young con man forges cheques worth millions and poses as a pilot, a doctor and a lawyer while an FBI agent pursues him.'),
 ('tt0108052','N/A','A German businessman saves the lives of more than a thousand Jewish refugees during the Holocaust by employing them in his factories.'),
 ('tt1375666','N/A','A thief who steals secrets through dream-sharing technology is given the task of planting an idea in the mind of a company heir.'),
 ('tt0468569','N/A','Batman faces the Joker, a criminal mastermind who wants to plunge Gotham City into anarchy.'),
 ('tt0372784','N/A','After training with a secret society, Bruce Wayne returns to Gotham City and becomes Batman to fight crime and corruption.'),
 ('tt0816692','N/A','A team of explorers travels through a wormhole in space to find a new home for humanity as Earth is dying.'),
 ('tt0133093','N/A','A computer hacker learns that the world he lives in is a simulation and joins a rebellion against the machines that control it.'),
 ('tt0120338','N/A','A poor artist and a rich young woman fall in love aboard the ill-fated maiden voyage of the Titanic.'),
 ('tt0407887','N/A','An undercover police officer and a mole in the police force try to identify each other while infiltrating an Irish gang in Boston.'),
 ('tt1345836','N/A','Eight years after the Joker, Bruce Wayne returns as Batman to protect Gotham City from the terrorist Bane.');

INSERT INTO name_basics VALUES
 ('nm0000158','Tom Hanks','1956',NULL,'actor,producer,director','tt0109830,tt0120815,tt0264464'),
 ('nm0000705','Robin Wright','1966',NULL,'actress,director','tt0109830'),
 ('nm0000641','Gary Sinise','1955',NULL,'actor,producer','tt0109830'),
 ('nm0000709','Robert Zemeckis','1951',NULL,'director,writer,producer','tt0109830'),
 ('nm0000354','Matt Damon','1970',NULL,'actor,producer,writer','tt0120815,tt0407887,tt0816692'),
 ('nm0000229','Steven Spielberg','1946',NULL,'director,producer,writer','tt0108052,tt0120815,tt0264464'),
 ('nm0000138','Leonardo DiCaprio','1974',NULL,'actor,producer','tt1375666,tt0120338,tt0407887,tt0264464'),
 ('nm0000553','Liam Neeson','1952',NULL,'actor','tt0108052,tt0372784'),
 ('nm0000146','Ralph Fiennes','1962',NULL,'actor,director','tt0108052'),
 ('nm0330687','Joseph Gordon-Levitt','1981',NULL,'actor,producer','tt1375666'),
 ('nm0680983','Elliot Page','1987',NULL,'actor,producer','tt1375666'),
 ('nm0634240','Christopher Nolan','1970',NULL,'writer,producer,director','tt1375666,tt0468569,tt0816692'),
 ('nm0000288','Christian Bale','1974',NULL,'actor,producer','tt0468569,tt0372784,tt1345836'),
 ('nm0005132','Heath Ledger','1979','2008','actor','tt0468569'),
 ('nm0000198','Gary Oldman','1958',NULL,'actor,producer','tt0468569,tt0372784'),
 ('nm0000190','Matthew McConaughey','1969',NULL,'actor,producer','tt0816692'),
 ('nm0004266','Anne Hathaway','1982',NULL,'actress,producer','tt0816692,tt1345836'),
 ('nm0000206','Keanu Reeves','1964',NULL,'actor,producer','tt0133093'),
 ('nm0000401','Laurence Fishburne','1961',NULL,'actor,producer','tt0133093'),
 ('nm0005251','Carrie-Anne Moss','1967',NULL,'actress','tt0133093'),
 ('nm0905154','Lana Wachowski','1965',NULL,'writer,director,producer','tt0133093'),
 ('nm0905152','Lilly Wachowski','1967',NULL,'writer,director,producer','tt0133093'),
 ('nm0000701','Kate Winslet','1975',NULL,'actress,producer','tt0120338'),
 ('nm0000116','James Cameron','1954',NULL,'writer,director,producer','tt0120338'),
 ('nm0000197','Jack Nicholson','1937',NULL,'actor,producer','tt0407887'),
 ('nm0000217','Martin Scorsese','1942',NULL,'director,producer,writer','tt0407887');

INSERT INTO title_principals VALUES
 ('tt0109830',1,'nm0000158','actor',NULL,'["Forrest Gump"]'),
 ('tt0109830',2,'nm0000705','actress',NULL,'["Jenny Curran"]'),
 ('tt0109830',3,'nm0000641','actor',NULL,'["Lieutenant Dan Taylor"]'),
 ('tt0109830',4,'nm0000709','director',NULL,NULL),
 ('tt0120815',1,'nm0000158','actor',NULL,'["Captain Miller"]'),
 ('tt0120815',2,'nm0000354','actor',NULL,'["Private Ryan"]'),
 ('tt0120815',3,'nm0000229','director',NULL,NULL),
 ('tt0264464',1,'nm0000138','actor',NULL,'["Frank Abagnale Jr."]'),
 ('tt0264464',2,'nm0000158','actor',NULL,'["Carl Hanratty"]'),
 ('tt0264464',3,'nm0000229','director',NULL,NULL),
 ('tt0108052',1,'nm0000553','actor',NULL,'["Oskar Schindler"]'),
 ('tt0108052',2,'nm0000146','actor',NULL,'["Amon Goeth"]'),
 ('tt0108052',3,'nm0000229','director',NULL,NULL),
 ('tt1375666',1,'nm0000138','actor',NULL,'["Cobb"]'),
 ('tt1375666',2,'nm0330687','actor',NULL,'["Arthur"]'),
 ('tt1375666',3,'nm0680983','actor',NULL,'["Ariadne"]'),
 ('tt1375666',4,'nm0634240','director',NULL,NULL),
 ('tt0468569',1,'nm0000288','actor',NULL,'["Bruce Wayne"]'),
 ('tt0468569',2,'nm0005132','actor',NULL,'["Joker"]'),
 ('tt0468569',3,'nm0000198','actor',NULL,'["Gordon"]'),
 ('tt0468569',4,'nm0634240','director',NULL,NULL),
 ('tt0372784',1,'nm0000288','actor',NULL,'["Bruce Wayne"]'),
 ('tt0372784',2,'nm0000553','actor',NULL,'["Ducard"]'),
 ('tt0372784',3,'nm0000198','actor',NULL,'["Jim Gordon"]'),
 ('tt0372784',4,'nm0634240','director',NULL,NULL),
 ('tt0816692',1,'nm0000190','actor',NULL,'["Cooper"]'),
 ('tt0816692',2,'nm0004266','actress',NULL,'["Brand"]'),
 ('tt0816692',3,'nm0000354','actor',NULL,'["Mann"]'),
 ('tt0816692',4,'nm0634240','director',NULL,NULL),
 ('tt0133093',1,'nm0000206','actor',NULL,'["Neo"]'),
 ('tt0133093',2,'nm0000401','actor',NULL,'["Morpheus"]'),
 ('tt0133093',3,'nm0005251','actress',NULL,'["Trinity"]'),
 ('tt0133093',4,'nm0905154','director',NULL,NULL),
 ('tt0133093',5,'nm0905152','director',NULL,NULL),
 ('tt0120338',1,'nm0000138','actor',NULL,'["Jack Dawson"]'),
 ('tt0120338',2,'nm0000701','actress',NULL,'["Rose Dewitt Bukater"]'),
 ('tt0120338',3,'nm0000116','director',NULL,NULL),
 ('tt0407887',1,'nm0000138','actor',NULL,'["Billy"]'),
 ('tt0407887',2,'nm0000354','actor',NULL,'["Colin Sullivan"]'),
 ('tt0407887',3,'nm0000197','actor',NULL,'["Frank Costello"]'),
 ('tt0407887',4,'nm0000217','director',NULL,NULL),
 ('tt1345836',1,'nm0000288','actor',NULL,'["Bruce Wayne"]'),
 ('tt1345836',2,'nm0000198','actor',NULL,'["Commissioner Gordon"]'),
 ('tt1345836',3,'nm0004266','actress',NULL,'["Selina"]'),
 ('tt1345836',4,'nm0634240','director',NULL,NULL);

INSERT INTO title_crew VALUES
 ('tt0109830','nm0000709',NULL),('tt0120815','nm0000229',NULL),('tt0264464','nm0000229',NULL),
 ('tt0108052','nm0000229',NULL),('tt1375666','nm0634240','nm0634240'),
 ('tt0468569','nm0634240','nm0634240'),('tt0372784','nm0634240','nm0634240'),
 ('tt0816692','nm0634240','nm0634240'),('tt0133093','nm0905154,nm0905152','nm0905154,nm0905152'),
 ('tt0120338','nm0000116','nm0000116'),('tt0407887','nm0000217',NULL),
 ('tt1345836','nm0634240','nm0634240');

-- The course provides wi ready-made. Here it is derived from the sample text so that the
-- keyword functions have something to work on. Fields: t=title, p=plot, c=character, n=name.
INSERT INTO wi (tconst, word, field, lexeme)
SELECT DISTINCT s.tconst, w.word, s.field, w.word
FROM (
  SELECT tconst, 't' AS field, primarytitle AS txt FROM title_basics
  UNION ALL SELECT tconst, 'p', plot FROM omdb_data
  UNION ALL SELECT tconst, 'c', characters FROM title_principals WHERE characters IS NOT NULL
  UNION ALL SELECT p.tconst, 'n', n.primaryname FROM title_principals p JOIN name_basics n ON n.nconst = p.nconst
) s
CROSS JOIN LATERAL regexp_split_to_table(lower(s.txt), '[^a-z0-9]+') AS w(word)
WHERE length(w.word) > 1
  AND w.word NOT IN ('the','and','of','to','in','an','his','her','he','she','is','for','with',
                     'on','by','as','at','from','who','their','that','into','after','while');

COMMIT;
