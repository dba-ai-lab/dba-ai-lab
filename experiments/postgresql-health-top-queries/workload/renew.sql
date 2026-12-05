-- Online renewal: push the due date of one loan by two weeks.
\set id random(1, 400000)
UPDATE library.loans SET due_on = due_on + 14 WHERE loan_id = :id;
