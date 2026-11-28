/**
 * Renderizador de cuestionarios en PDF tamaño Carta, blanco y negro, alto contraste.
 * Plantilla "Aventura con Axi" (shared/pdf/axi-sheet.js).
 * Nunca incluye las respuestas correctas ni pistas reveladoras: está listo para fotocopiar.
 */
import PDFDocument from 'pdfkit';
import { drawQuestionVisual, isSideVisual, questionVisualHeight, questionVisualWidth } from '../../shared/pdf/question-visual.js';
import {
  CARD_RADIUS,
  CONTENT_BOTTOM,
  CW,
  INK,
  M,
  drawBadge,
  drawContinuation,
  drawNoteBox,
  drawPageChrome,
  drawTicketHeader,
} from '../../shared/pdf/axi-sheet.js';

const CARD_TOP = 12; // espacio para la insignia "Pregunta N" sobre la tarjeta
const CARD_GAP = 8;
const PROMPT_WIDTH = CW - 52;
const OPTION_WIDTH = CW - 76;
const SIDE_GAP = 18; // separación entre el texto y un dibujo a la derecha
const INSTRUCTION =
  'Lee con calma cada pregunta y responde sin prisa. No hay tiempo límite. En opción múltiple o verdadero/falso rellena un solo círculo.';

/**
 * Medidas de la tarjeta (una sola fuente para medir y dibujar).
 * Pizza, pastel y chocolate van a la DERECHA del enunciado y las opciones: así una pregunta con
 * dibujo mide casi lo mismo que una sin dibujo y 4 caben en una hoja (menos fotocopias).
 * La tira `plain`, que es ancha, sigue debajo del enunciado.
 */
function cardLayout(doc, question) {
  const visualHeight = questionVisualHeight(question.visual);
  const side = visualHeight > 0 && isSideVisual(question.visual);
  const sideWidth = side ? questionVisualWidth(question.visual) + SIDE_GAP : 0;
  const promptWidth = PROMPT_WIDTH - sideWidth;
  const optionWidth = OPTION_WIDTH - sideWidth;
  doc.font('Helvetica-Bold').fontSize(10);
  const promptHeight = doc.heightOfString(question.prompt, { width: promptWidth });
  doc.font('Helvetica').fontSize(9.5);
  const rows = question.questionType === 'multiple_choice'
    ? question.options.map((opt) => Math.max(15, doc.heightOfString(opt.text, { width: optionWidth }) + 3))
    : [];
  const answer = question.questionType === 'multiple_choice' ? rows.reduce((sum, h) => sum + h, 0)
    : question.questionType === 'true_false' ? 22 : 26;
  const text = promptHeight + 8 + answer;
  const body = side ? Math.max(text, visualHeight) : text + (visualHeight ? visualHeight + 8 : 0);
  return { side, visualHeight, promptWidth, optionWidth, promptHeight, rows, height: 10 + body + 4 };
}

function cardHeight(doc, question) {
  return cardLayout(doc, question).height;
}

/** Folio, nombre, fecha, casilla de apoyo opcional e instrucciones. Devuelve la Y donde empiezan las preguntas. */
function drawHeader(doc, quiz, groupLabel, supportField) {
  const detail = `${quiz.skill.name} · ${quiz.grade}.º grado${groupLabel ? ` · ${groupLabel}` : ''}`;
  drawTicketHeader(doc, { heading: 'Axi · Hoja de evaluación', title: quiz.title, detail, mood: 'celebra' });

  const y = M + 96;
  doc.fillColor(INK).font('Helvetica-Bold').fontSize(9.5).text('Nombre:', M, y, { lineBreak: false });
  doc.lineWidth(0.8).moveTo(M + 48, y + 11).lineTo(M + 244, y + 11).stroke(INK);
  doc.font('Helvetica-Bold').fontSize(9.5).text('Fecha:', M + 256, y, { lineBreak: false });
  doc.lineWidth(0.8).moveTo(M + 294, y + 11).lineTo(M + 374, y + 11).stroke(INK);
  doc.font('Helvetica-Bold').fontSize(9.5).text('Folio:', M + 384, y, { lineBreak: false });
  doc.lineWidth(0.8).moveTo(M + 416, y + 11).lineTo(M + CW, y + 11).stroke(INK);
  doc.font('Helvetica').fontSize(7).text('(lo llena el docente)', M + 416, y + 13, {
    width: CW - 416,
    align: 'right',
    lineBreak: false,
  });

  let top = y + 22;
  if (supportField) {
    // Casilla general de apoyo (Modo Papel). La marca el docente; tono neutro, sin castigo.
    doc.font('Helvetica-Bold').fontSize(9).text('Apoyo durante la prueba', M, top, { lineBreak: false });
    doc.font('Helvetica').fontSize(8.5).text('(lo marca el docente):', M + 122, top + 0.5, { lineBreak: false });
    for (const [x, label] of [[M + 238, 'Sin tarjetas de pistas'], [M + 370, 'Usó tarjetas de pistas']]) {
      doc.lineWidth(1).circle(x, top + 4.5, 5).stroke(INK);
      doc.font('Helvetica').fontSize(9).text(label, x + 9, top, { lineBreak: false });
    }
    top += 20;
  }
  return drawNoteBox(doc, INSTRUCTION, top) + 10;
}

function drawQuestionCard(doc, question, y, h) {
  doc.lineWidth(1.5).roundedRect(M, y, CW, h, CARD_RADIUS).stroke(INK);
  drawBadge(doc, `Pregunta ${question.position}`, y);

  const layout = cardLayout(doc, question);
  doc.fillColor(INK).font('Helvetica-Bold').fontSize(10).text(question.prompt, M + 40, y + 10, { width: layout.promptWidth });
  let top = y + 10 + layout.promptHeight + 8;
  if (layout.side) {
    // A la derecha, centrado en el alto del contenido.
    const width = questionVisualWidth(question.visual);
    const bodyHeight = h - 14;
    drawQuestionVisual(doc, question.visual, M + CW - 16 - width, y + 10 + (bodyHeight - layout.visualHeight) / 2, width);
  } else if (layout.visualHeight) {
    drawQuestionVisual(doc, question.visual, M + 40, top, PROMPT_WIDTH);
    top += layout.visualHeight + 8;
  }

  if (question.questionType === 'multiple_choice') {
    const { rows } = layout;
    let oy = top;
    question.options.forEach((opt, i) => {
      doc.lineWidth(1).circle(M + 50, oy + 5.5, 6).stroke(INK);
      doc.fillColor(INK).font('Helvetica-Bold').fontSize(7.5).text(opt.label, M + 44, oy + 2.4, {
        width: 12,
        align: 'center',
        lineBreak: false,
      });
      doc.font('Helvetica').fontSize(9.5).text(opt.text, M + 64, oy + 1.5, { width: layout.optionWidth });
      oy += rows[i];
    });
  } else if (question.questionType === 'true_false') {
    for (const [cx, key, label] of [[M + 50, 'V', 'Verdadero'], [M + 190, 'F', 'Falso']]) {
      doc.lineWidth(1).circle(cx, top + 6, 7).stroke(INK);
      doc.fillColor(INK).font('Helvetica-Bold').fontSize(8).text(key, cx - 2.8, top + 2.2, { lineBreak: false });
      doc.font('Helvetica').fontSize(9.5).text(label, cx + 13, top + 0.5, { lineBreak: false });
    }
  } else {
    doc.fillColor(INK).font('Helvetica').fontSize(9.5).text('Respuesta:', M + 40, top + 4, { lineBreak: false });
    doc.lineWidth(0.8).moveTo(M + 100, top + 15).lineTo(M + CW - 14, top + 15).stroke(INK);
  }
}

/**
 * Genera el buffer PDF Carta blanco y negro de un cuestionario (sin respuestas).
 *
 * @param {object} quiz DTO de detalle del cuestionario.
 * @param {{ groupLabel?: string | null, supportField?: boolean }} [options] `supportField` agrega la casilla general de apoyo (Modo Papel).
 * @returns {Promise<Buffer>}
 */
export function renderQuizPdf(quiz, { groupLabel = null, supportField = false } = {}) {
  return new Promise((resolve, reject) => {
    const doc = new PDFDocument({
      size: 'LETTER',
      margin: M,
      bufferPages: true,
      info: {
        Title: `${quiz.title} — Axi`,
        Author: 'Axi Diagnóstico Educativo',
        Subject: `${quiz.skill.name} · ${quiz.grade}.º grado`,
      },
    });
    const chunks = [];
    doc.on('data', (chunk) => chunks.push(chunk));
    doc.on('end', () => resolve(Buffer.concat(chunks)));
    doc.on('error', reject);

    try {
      let y = drawHeader(doc, quiz, groupLabel, supportField);
      for (const question of quiz.questions) {
        const h = cardHeight(doc, question);
        if (y + CARD_TOP + h > CONTENT_BOTTOM) {
          doc.addPage();
          y = drawContinuation(doc, quiz.title);
        }
        drawQuestionCard(doc, question, y + CARD_TOP, h);
        y += CARD_TOP + h + CARD_GAP;
      }

      drawPageChrome(doc, `Axi · ${quiz.skill.name} · ${quiz.grade}.º grado · Hoja imprimible sin respuestas`);
      doc.end();
    } catch (error) {
      doc.destroy();
      reject(error);
    }
  });
}
