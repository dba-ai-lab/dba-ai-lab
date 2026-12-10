-- A tiny issue tracker. The writer adds one issue + one comment every ~0.2 s.
CREATE TABLE projects (
  project_id  int PRIMARY KEY,
  name        text NOT NULL
);
CREATE TABLE issues (
  issue_id    bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  project_id  int NOT NULL REFERENCES projects,
  title       text NOT NULL,
  created_at  timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE TABLE comments (
  comment_id  bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  issue_id    bigint NOT NULL REFERENCES issues,
  body        text NOT NULL,
  created_at  timestamptz NOT NULL DEFAULT clock_timestamp()
);
INSERT INTO projects VALUES
  (1, 'harbor-ci'), (2, 'lumen-docs'), (3, 'quartz-api'), (4, 'tidepool-web'), (5, 'kestrel-mobile');
