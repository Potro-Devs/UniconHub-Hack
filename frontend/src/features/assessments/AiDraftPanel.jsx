import { useEffect, useRef, useState } from 'react';
import { COLORS } from '@/config/brand';
import { FormMessage } from '@/shared/components/FormMessage';
import { buttonStyle } from '@/shared/styles/ui';
import { SKILL_OPTIONS, skillFirstGrade, skillFitsGrade } from './assessments.logic';

const LIMITS = { topic: 120, objective: 300, learnings: 5, learning: 200 };
const PRIVACY_HELP_ID = 'qb-ai-privacy';

/**
 * Panel "Crear borrador con IA" del constructor. Solo pide y muestra el borrador; la pantalla
 * (`QuizzesBuilderScreen`) es dueña de la petición, del borrador y de guardar.
 * A la IA solo le llegan grado, habilidad y lo que escribe la docente (nunca datos de alumnos).
 */
export function AiDraftPanel({
  status,
  groupGrade,
  skillCode,
  phase,
  error,
  pendingChoice,
  result,
  onGenerate,
  onCancel,
  onChoose,
  onGoToReview,
}) {
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState({ topic: '', objective: '', learnings: '', questionCount: 5 });
  const resultRef = useRef(null);

  useEffect(() => {
    if (result) resultRef.current?.focus();
  }, [result]);

  const skillName = SKILL_OPTIONS.find((s) => s.code === skillCode)?.name ?? 'la habilidad';
  const maxQuestions = status?.maxQuestions ?? 8;
  const learnings = form.learnings.split('\n').map((l) => l.trim()).filter(Boolean);
  const fitsGrade = groupGrade ? skillFitsGrade(skillCode, groupGrade) : false;
  const outOfQuota = status?.remainingThisHour === 0;
  const loading = phase === 'loading';

  if (!status?.enabled) {
    return (
      <section className="qb-panel qb-ai-panel" aria-labelledby="qb-ai-title">
        <h2 id="qb-ai-title" className="font-display" style={{ margin: 0, fontSize: '18px' }}>Crear borrador con IA</h2>
        <p style={{ margin: 0, fontSize: '14px', color: COLORS.muted }}>
          La generación con IA no está configurada en este servidor. Puedes armar tu cuestionario abajo.
        </p>
      </section>
    );
  }

  const blockReason = !groupGrade
    ? 'Elige un grupo para saber el grado.'
    : !fitsGrade
      ? `${skillName} se trabaja desde ${skillFirstGrade(skillCode)}.º; elige otra habilidad en «Datos del cuestionario».`
      : learnings.length > LIMITS.learnings
        ? `Escribe como máximo ${LIMITS.learnings} aprendizajes esperados.`
        : outOfQuota
          ? 'Ya usaste los borradores con IA de esta hora.'
          : '';

  // Va dentro del <form> del constructor: sin <form> propio para no disparar Guardar.
  const submit = () => {
    if (blockReason || !form.topic.trim()) return;
    onGenerate({
      topic: form.topic.trim(),
      objective: form.objective.trim(),
      expectedLearnings: learnings,
      questionCount: Number(form.questionCount),
    });
  };

  const field = (key) => (e) => setForm((prev) => ({ ...prev, [key]: e.target.value }));

  return (
    <section className="qb-panel qb-ai-panel" aria-labelledby="qb-ai-title" aria-busy={loading}>
      <div className="qb-ai-head">
        <div>
          <h2 id="qb-ai-title" className="font-display" style={{ margin: 0, fontSize: '18px' }}>Crear borrador con IA</h2>
          <span style={{ fontSize: '13px', color: COLORS.muted }}>
            {skillName} · {groupGrade ? `${groupGrade}.º grado (del grupo activo)` : 'sin grupo'}
            {typeof status.remainingThisHour === 'number' && ` · te quedan ${status.remainingThisHour} esta hora`}
          </span>
        </div>
        <button type="button" aria-expanded={open} onClick={() => setOpen((v) => !v)} style={buttonStyle('secondary')}>
          {open ? 'Ocultar' : 'Abrir'}
        </button>
      </div>

      {open && (
        <div
          role="group"
          aria-label="Datos para el borrador con IA"
          className="qb-ai-form"
          onKeyDown={(e) => {
            if (e.key === 'Enter' && e.target.tagName === 'INPUT') {
              e.preventDefault();
              submit();
            }
          }}
        >
          <p id={PRIVACY_HELP_ID} className="qb-ai-notice">
            No escribas nombres de alumnos ni datos personales. La IA propone; tú revisas y decides qué se guarda.
          </p>

          <div className="qb-field">
            <label htmlFor="qb-ai-topic" className="qb-label">Tema</label>
            <input id="qb-ai-topic" className="qb-input" maxLength={LIMITS.topic} aria-required="true" value={form.topic}
              aria-describedby={PRIVACY_HELP_ID} placeholder="Ej. Fracciones con pizzas" onChange={field('topic')} disabled={loading} />
          </div>
          <div className="qb-field">
            <label htmlFor="qb-ai-objective" className="qb-label">Objetivo (opcional)</label>
            <textarea id="qb-ai-objective" className="qb-textarea" rows={2} maxLength={LIMITS.objective} value={form.objective}
              aria-describedby={PRIVACY_HELP_ID} onChange={field('objective')} disabled={loading} />
          </div>
          <div className="qb-field">
            <label htmlFor="qb-ai-learnings" className="qb-label">
              Aprendizajes esperados (opcional, uno por línea · {Math.min(learnings.length, 99)} de {LIMITS.learnings})
            </label>
            <textarea id="qb-ai-learnings" className="qb-textarea" rows={3} maxLength={(LIMITS.learning + 1) * LIMITS.learnings}
              value={form.learnings} aria-describedby={PRIVACY_HELP_ID} onChange={field('learnings')} disabled={loading} />
          </div>
          <div className="qb-field">
            <label htmlFor="qb-ai-count" className="qb-label">Número de preguntas</label>
            <select id="qb-ai-count" className="qb-select" value={form.questionCount} onChange={field('questionCount')} disabled={loading}>
              {Array.from({ length: maxQuestions - 2 }, (_, i) => i + 3).map((n) => (
                <option key={n} value={n}>{n}</option>
              ))}
            </select>
          </div>

          {blockReason && <p className="qb-ai-hint">{blockReason}</p>}
          <FormMessage message={error} />

          {loading ? (
            <div className="qb-ai-actions">
              <span role="status" style={{ fontSize: '14px', fontWeight: 700 }}>
                Creando tus preguntas… esto puede tardar hasta un minuto.
              </span>
              <button type="button" onClick={onCancel} style={buttonStyle('secondary')}>Cancelar</button>
            </div>
          ) : (
            <div className="qb-ai-actions">
              <button type="button" onClick={submit} disabled={Boolean(blockReason) || !form.topic.trim()}
                style={buttonStyle('primary', { disabled: Boolean(blockReason) || !form.topic.trim() })}>
                Generar borrador
              </button>
            </div>
          )}
        </div>
      )}

      {pendingChoice && (
        <div className="qb-ai-choice" role="group" aria-labelledby="qb-ai-choice-title">
          <strong id="qb-ai-choice-title">Tu borrador con IA está listo. ¿Qué hacemos con tus preguntas actuales?</strong>
          <span style={{ fontSize: '13px' }}>Nada se guarda hasta que des Guardar.</span>
          <div className="qb-ai-actions">
            <button type="button" onClick={() => onChoose('append')} style={buttonStyle('primary')}>Agregar al final</button>
            <button type="button" onClick={() => onChoose('replace')} style={buttonStyle('secondary')}>
              Reemplazar mis {pendingChoice.currentCount} preguntas
            </button>
            <button type="button" onClick={() => onChoose(null)} style={buttonStyle('ghost')}>Descartar borrador</button>
          </div>
        </div>
      )}

      {result && (
        <div ref={resultRef} tabIndex={-1} className="qb-ai-result" role="status">
          <strong>Borrador con IA – revísalo antes de guardar</strong>
          <span style={{ fontSize: '14px' }}>
            {result.usable} {result.usable === 1 ? 'pregunta lista' : 'preguntas listas'} · {result.flagged} por revisar
            {result.discarded > 0 && ` · ${result.discarded} descartada${result.discarded === 1 ? '' : 's'} por no cumplir las reglas`}
          </span>
          {result.belowMinimum && (
            <span style={{ fontSize: '14px' }}>Agrega preguntas a mano hasta tener al menos 3 para poder guardar.</span>
          )}
          {result.flagged > 0 && (
            <div>
              <button type="button" onClick={onGoToReview} style={buttonStyle('secondary')}>Ir a la primera por revisar</button>
            </div>
          )}
        </div>
      )}
    </section>
  );
}
