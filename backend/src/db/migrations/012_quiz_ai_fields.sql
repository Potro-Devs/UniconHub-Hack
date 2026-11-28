-- 012 · Campos para cuestionarios con borrador de IA (y para los manuales).
-- `hint` sigue siendo la pista de nivel 1; se agregan los niveles 2 y 3 y el gráfico como dato
-- (`{ type, theme, parts, shaded }`, igual que `questions.visual`). `errorTag` y `errorExplanation`
-- viven dentro de `options_json`. Los cuestionarios viejos (1 pista, sin gráfico) siguen cargando.

ALTER TABLE quiz_questions ADD COLUMN hint_2 TEXT NOT NULL DEFAULT '';
ALTER TABLE quiz_questions ADD COLUMN hint_3 TEXT NOT NULL DEFAULT '';
ALTER TABLE quiz_questions ADD COLUMN visual TEXT;
ALTER TABLE quizzes ADD COLUMN ai_assisted INTEGER NOT NULL DEFAULT 0 CHECK (ai_assisted IN (0, 1));
