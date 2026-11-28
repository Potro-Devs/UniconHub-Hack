import assert from 'node:assert/strict';
import { test } from 'node:test';
import { getFocusTrapTarget } from '../src/features/student-portal/achievementsAlbum.logic.js';

test('Tab avanza circularmente dentro de los controles de la celebración', () => {
  const skip = { id: 'skip' };
  const sound = { id: 'sound' };
  const back = { id: 'back' };
  const elements = [skip, sound, back];

  assert.equal(getFocusTrapTarget(elements, skip, false), sound);
  assert.equal(getFocusTrapTarget(elements, sound, false), back);
  assert.equal(getFocusTrapTarget(elements, back, false), skip);
});

test('Shift+Tab retrocede circularmente dentro de los controles de la celebración', () => {
  const skip = { id: 'skip' };
  const sound = { id: 'sound' };
  const back = { id: 'back' };
  const elements = [skip, sound, back];

  assert.equal(getFocusTrapTarget(elements, back, true), sound);
  assert.equal(getFocusTrapTarget(elements, sound, true), skip);
  assert.equal(getFocusTrapTarget(elements, skip, true), back);
});

test('si el foco está fuera del diálogo, Tab va al primero y Shift+Tab al último', () => {
  const skip = { id: 'skip' };
  const back = { id: 'back' };
  const outside = { id: 'outside' };
  const elements = [skip, back];

  assert.equal(getFocusTrapTarget(elements, null, false), skip);
  assert.equal(getFocusTrapTarget(elements, outside, false), skip);
  assert.equal(getFocusTrapTarget(elements, null, true), back);
  assert.equal(getFocusTrapTarget(elements, outside, true), back);
});

test('con un solo elemento enfocable, Tab y Shift+Tab permanecen en él', () => {
  const back = { id: 'back' };

  assert.equal(getFocusTrapTarget([back], back, false), back);
  assert.equal(getFocusTrapTarget([back], back, true), back);
});

test('sin elementos enfocables devuelve null', () => {
  assert.equal(getFocusTrapTarget([], null, false), null);
  assert.equal(getFocusTrapTarget(null, null, true), null);
});
