import { APP_NAME, LEVELS } from '../../config/brand.js';

export const MIN_QUESTIONS_PER_QUIZ = 3;

export const SKILL_OPTIONS = [
  { code: 'fractions', name: 'Fracciones' },
  { code: 'multiplication', name: 'Multiplicación' },
  { code: 'place_value', name: 'Valor posicional' },
  { code: 'problem_solving', name: 'Resolución de problemas' },
  { code: 'reading_comprehension', name: 'Comprensión lectora' },
];

export const GRADE_OPTIONS = [1, 2, 3, 4, 5, 6];

/** Grado desde el que se trabaja cada habilidad (igual que `SKILL_GRADE_RANGE` del backend). */
const SKILL_FIRST_GRADE = { fractions: 3, multiplication: 2 };
export const skillFitsGrade = (skillCode, grade) => Number(grade) >= (SKILL_FIRST_GRADE[skillCode] ?? 1);
export const skillFirstGrade = (skillCode) => SKILL_FIRST_GRADE[skillCode] ?? 1;

export const QUESTION_TYPE_META = {
  multiple_choice: { code: 'multiple_choice', label: 'Opción múltiple', short: 'Opción múltiple' },
  true_false: { code: 'true_false', label: 'Verdadero o falso', short: 'V / F' },
  fill_blank: { code: 'fill_blank', label: 'Completar la frase', short: 'Completar' },
};

export const ORIGIN_FILTERS = [
  { id: 'all', label: 'Todos' },
  { id: 'recommended', label: 'Mejores para tu grupo' },
  { id: 'own', label: 'Mis cuestionarios' },
  { id: 'other_teachers', label: 'De otros docentes' },
  { id: 'preloaded', label: 'Precargados' },
];

export const ORIGIN_LABELS = {
  own: 'Tu cuestionario',
  other_teacher: 'De otro docente',
  preloaded: `Precargado por ${APP_NAME}`,
};

export const HINT_LEVEL_LABELS = [
  'Pista 1 · qué observar',
  'Pista 2 · un paso',
  'Pista 3 · ejemplo con otros datos',
];

/** Motivos de revisión de un borrador con IA, en lenguaje para la docente. */
export const AI_REVIEW_LABELS = {
  HINT_REVEALS_ANSWER: 'Una pista podría revelar la respuesta.',
  VISUAL_REMOVED: 'Se quitó el dibujo porque no era válido para esta pregunta.',
  UNKNOWN_ERROR_TAG: 'Algún error típico no está en el catálogo de la habilidad.',
};

const EMPTY_HINTS = () => ['', '', ''];
const clean = (text) => (text ?? '').trim().replace(/\s+/g, ' ');
/** Pistas de una pregunta (3 niveles); los cuestionarios viejos solo traen `hint`. */
const hintsOf = (q) => {
  const hints = Array.isArray(q.hints) ? q.hints : [q.hint ?? ''];
  return [0, 1, 2].map((i) => hints[i] ?? '');
};

let uidCounter = 1;
const nextUid = () => `q-${Date.now()}-${uidCounter++}`;

export function createEmptyQuestion(questionType = 'multiple_choice') {
  const base = {
    uid: nextUid(),
    questionType,
    prompt: '',
    hints: EMPTY_HINTS(),
    visual: null,
  };

  if (questionType === 'true_false') {
    return {
      ...base,
      options: [
        { label: 'A', text: 'Verdadero', isCorrect: true },
        { label: 'B', text: 'Falso', isCorrect: false },
      ],
      correctAnswer: 'Verdadero',
    };
  }

  if (questionType === 'fill_blank') {
    return {
      ...base,
      options: [],
      correctAnswer: '',
    };
  }

  return {
    ...base,
    options: ['A', 'B', 'C', 'D'].map((label, idx) => ({
      label,
      text: '',
      isCorrect: idx === 0,
      errorTag: null,
      errorExplanation: '',
    })),
    correctAnswer: '',
  };
}

export function createEmptyQuizDraft(defaultGrade = 3) {
  return {
    id: null,
    title: '',
    description: '',
    skillCode: 'fractions',
    grade: defaultGrade >= 1 && defaultGrade <= 6 ? defaultGrade : 3,
    aiAssisted: false,
    contentReviewed: false,
    questions: [createEmptyQuestion('multiple_choice')],
  };
}

export function quizDetailToDraft(quiz) {
  return {
    id: quiz.id,
    title: quiz.title ?? '',
    description: quiz.description ?? '',
    skillCode: quiz.skill?.code ?? 'fractions',
    grade: quiz.grade ?? 3,
    aiAssisted: Boolean(quiz.aiAssisted),
    contentReviewed: false,
    questions: (quiz.questions ?? []).map((q) => {
      const common = { uid: nextUid(), prompt: q.prompt ?? '', hints: hintsOf(q), visual: q.visual ?? null };
      if (q.questionType === 'multiple_choice') {
        const padded = ['A', 'B', 'C', 'D'].map((label, idx) => {
          const existing = q.options?.[idx];
          return {
            label,
            text: existing?.text ?? '',
            isCorrect: Boolean(existing?.isCorrect),
            errorTag: existing?.errorTag ?? null,
            errorExplanation: existing?.errorExplanation ?? '',
          };
        });
        if (!padded.some((o) => o.isCorrect)) padded[0].isCorrect = true;
        return {
          ...common,
          questionType: 'multiple_choice',
          options: padded,
          correctAnswer: padded.find((o) => o.isCorrect)?.text ?? '',
        };
      }
      if (q.questionType === 'true_false') {
        const answer = q.correctAnswer === 'Falso' ? 'Falso' : 'Verdadero';
        return {
          ...common,
          questionType: 'true_false',
          options: [
            { label: 'A', text: 'Verdadero', isCorrect: answer === 'Verdadero' },
            { label: 'B', text: 'Falso', isCorrect: answer === 'Falso' },
          ],
          correctAnswer: answer,
        };
      }
      return {
        ...common,
        questionType: 'fill_blank',
        options: [],
        correctAnswer: q.correctAnswer ?? '',
      };
    }),
  };
}

/**
 * Cambia el tipo de pregunta conservando el enunciado y la pista.
 */
export function switchQuestionType(question, nextType) {
  if (question.questionType === nextType) return question;
  const fresh = createEmptyQuestion(nextType);
  return {
    ...fresh,
    uid: question.uid,
    prompt: question.prompt,
    hints: hintsOf(question),
    visual: question.visual ?? null,
  };
}

/** ¿El constructor ya tiene algo escrito (para preguntar si reemplazar o agregar)? */
export function draftHasContent(draft) {
  return (draft.questions ?? []).some(
    (q) => clean(q.prompt) || (q.questionType === 'multiple_choice' && (q.options ?? []).some((o) => clean(o.text))),
  );
}

/**
 * Pasa un borrador de IA (`POST /assessments/quizzes/ai-drafts`) al constructor.
 * `mode`: 'replace' (cambia las preguntas) o 'append' (las agrega al final, sin las vacías).
 * Nada se guarda: la docente revisa y da Guardar.
 */
export function mapAiDraftToBuilderDraft(current, aiDraft, mode = 'replace') {
  const aiQuestions = (aiDraft.questions ?? []).map((q) => ({
    uid: nextUid(),
    questionType: 'multiple_choice',
    prompt: q.prompt ?? '',
    hints: hintsOf(q),
    visual: q.visual ?? null,
    options: ['A', 'B', 'C', 'D'].map((label, idx) => ({
      label,
      text: q.options?.[idx]?.text ?? '',
      isCorrect: Boolean(q.options?.[idx]?.isCorrect),
      errorTag: q.options?.[idx]?.errorTag ?? null,
      errorExplanation: q.options?.[idx]?.errorExplanation ?? '',
    })),
    correctAnswer: q.options?.find((o) => o.isCorrect)?.text ?? '',
    review: q.review?.status === 'needs_review' ? { problems: q.review.problems ?? [] } : null,
  }));
  const kept = mode === 'append' ? (current.questions ?? []).filter((q) => draftHasContent({ questions: [q] })) : [];
  const questions = [...kept, ...aiQuestions];
  return {
    ...current,
    title: clean(current.title) ? current.title : aiDraft.title ?? '',
    skillCode: aiDraft.skillCode ?? current.skillCode,
    grade: aiDraft.grade ?? current.grade,
    aiAssisted: true,
    contentReviewed: false,
    questions: questions.length ? questions : [createEmptyQuestion('multiple_choice')],
  };
}

/** Preguntas del borrador con IA que siguen marcadas para revisión (sin editar). */
export function pendingReviewIndexes(draft) {
  return (draft.questions ?? []).flatMap((q, idx) => (q.review ? [idx] : []));
}

/** Mensaje para la docente según el código de error del borrador con IA. */
export function aiDraftErrorMessage(error) {
  const code = error?.code;
  if (code === 'AI_RATE_LIMITED') {
    const minutes = Math.max(1, Math.ceil((error.details?.retryAfterSeconds ?? 60) / 60));
    return `Ya usaste los borradores con IA disponibles. Podrás pedir otro en unos ${minutes} min; mientras, puedes seguir a mano.`;
  }
  if (code === 'AI_TIMEOUT' || error?.name === 'TimeoutError') return 'La IA tardó demasiado. Intenta con menos preguntas.';
  if (code === 'PERSONAL_DATA_DETECTED') return 'Quita el nombre o folio del alumno del texto. Usa nombres inventados.';
  if (code === 'SKILL_NOT_IN_GRADE') return error.message || 'Esa habilidad no se trabaja en el grado de tu grupo.';
  if (code === 'AI_DRAFT_IN_PROGRESS') return 'Ya estás generando un borrador. Espera a que termine.';
  if (code === 'AI_DISABLED') return 'La generación con IA no está configurada en este servidor.';
  return error?.message || 'La IA no pudo preparar el borrador. Inténtalo de nuevo en un momento.';
}

/**
 * Valida y normaliza un borrador de cuestionario antes de enviarlo al backend.
 * Devuelve `{ valid: true, payload }` o `{ valid: false, error, focusIndex }`.
 */
export function validateQuizDraft(draft) {
  const title = (draft.title ?? '').trim().replace(/\s+/g, ' ');
  if (!title) {
    return { valid: false, error: 'Escribe un título para tu cuestionario.', focusIndex: null };
  }
  const description = (draft.description ?? '').trim().replace(/\s+/g, ' ');

  if (!Array.isArray(draft.questions) || draft.questions.length === 0) {
    return { valid: false, error: 'Agrega al menos una pregunta al cuestionario.', focusIndex: 0 };
  }
  const pending = pendingReviewIndexes(draft);
  if (pending.length > 0) {
    return {
      valid: false,
      error: `Revisa la pregunta ${pending[0] + 1} marcada con «Revisar» antes de guardar.`,
      focusIndex: pending[0],
    };
  }
  if (draft.aiAssisted && !draft.contentReviewed) {
    return { valid: false, error: 'Marca «Revisé el contenido» antes de guardar el borrador con IA.', focusIndex: null };
  }
  if (draft.questions.length < MIN_QUESTIONS_PER_QUIZ) {
    return {
      valid: false,
      error: `Cada cuestionario necesita al menos ${MIN_QUESTIONS_PER_QUIZ} preguntas.`,
      focusIndex: draft.questions.length - 1,
    };
  }

  const normalizedQuestions = [];
  for (let i = 0; i < draft.questions.length; i += 1) {
    const q = draft.questions[i];
    const prompt = (q.prompt ?? '').trim().replace(/\s+/g, ' ');
    if (!prompt) {
      return {
        valid: false,
        error: `Escribe el enunciado de la pregunta ${i + 1}.`,
        focusIndex: i,
      };
    }

    const hints = hintsOf(q).map(clean);
    const visual = q.visual ?? null;

    if (q.questionType === 'multiple_choice') {
      const filledOptions = (q.options ?? [])
        .map((opt) => ({ ...opt, text: (opt.text ?? '').trim().replace(/\s+/g, ' ') }))
        .filter((opt) => opt.text.length > 0);

      if (filledOptions.length < 2) {
        return {
          valid: false,
          error: `Escribe al menos 2 opciones de respuesta en la pregunta ${i + 1}.`,
          focusIndex: i,
        };
      }

      const relabeled = filledOptions.slice(0, 4).map((opt, idx) => ({
        label: 'ABCD'[idx],
        text: opt.text,
        isCorrect: Boolean(opt.isCorrect),
        errorTag: opt.isCorrect ? null : opt.errorTag ?? null,
        errorExplanation: opt.isCorrect ? null : clean(opt.errorExplanation) || null,
      }));

      const correctCount = relabeled.filter((o) => o.isCorrect).length;
      if (correctCount !== 1) {
        return {
          valid: false,
          error: `Selecciona la respuesta correcta en la pregunta ${i + 1} (asegúrate de que esa opción tenga texto).`,
          focusIndex: i,
        };
      }

      normalizedQuestions.push({
        questionType: 'multiple_choice',
        prompt,
        options: relabeled,
        correctAnswer: relabeled.find((o) => o.isCorrect).text,
        hints,
        visual,
      });
    } else if (q.questionType === 'true_false') {
      const answer = q.correctAnswer === 'Falso' ? 'Falso' : 'Verdadero';
      normalizedQuestions.push({
        questionType: 'true_false',
        prompt,
        options: [
          { label: 'A', text: 'Verdadero', isCorrect: answer === 'Verdadero' },
          { label: 'B', text: 'Falso', isCorrect: answer === 'Falso' },
        ],
        correctAnswer: answer,
        hints,
        visual,
      });
    } else {
      const correctAnswer = (q.correctAnswer ?? '').trim().replace(/\s+/g, ' ');
      if (!correctAnswer) {
        return {
          valid: false,
          error: `Escribe la respuesta exacta para completar la frase en la pregunta ${i + 1}.`,
          focusIndex: i,
        };
      }
      normalizedQuestions.push({
        questionType: 'fill_blank',
        prompt,
        options: [],
        correctAnswer,
        hints,
        visual,
      });
    }
  }

  return {
    valid: true,
    payload: {
      title,
      description,
      skillCode: draft.skillCode,
      grade: Number(draft.grade),
      aiAssisted: Boolean(draft.aiAssisted),
      questions: normalizedQuestions,
    },
  };
}

/**
 * Desglose de los cuestionarios creados por el docente actual.
 */
export function summarizeOwnQuizzes(quizzes = []) {
  const own = quizzes.filter((q) => q.origin === 'own');
  const totalQuestions = own.reduce((sum, q) => sum + (q.questionCount ?? 0), 0);
  const bySkillMap = new Map();
  for (const q of own) {
    const code = q.skill?.code ?? 'other';
    const current = bySkillMap.get(code) ?? { code, name: q.skill?.name ?? 'General', count: 0, questions: 0 };
    current.count += 1;
    current.questions += q.questionCount ?? 0;
    bySkillMap.set(code, current);
  }
  return {
    ownQuizzes: own,
    totalQuizzes: own.length,
    totalQuestions,
    bySkill: Array.from(bySkillMap.values()),
  };
}

export function getLevelStyle(levelCode) {
  return LEVELS.find((l) => l.code === levelCode) ?? {
    code: 'not_evaluated',
    label: 'Sin evaluar',
    bg: '#EEF2F9',
    fg: '#4A5573',
    solid: '#8A93AB',
  };
}
