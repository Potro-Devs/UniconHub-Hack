export const FOCUSABLE_SELECTOR =
  'button:not([disabled]), [href], input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])';

/**
 * Calcula el siguiente elemento que debe recibir el foco dentro de un diálogo modal
 * para mantener un focus trap circular con Tab y Shift+Tab.
 */
export function getFocusTrapTarget(focusableElements, activeElement, shiftKey) {
  if (!focusableElements || focusableElements.length === 0) return null;
  const index = focusableElements.indexOf(activeElement);
  if (shiftKey) {
    return index <= 0
      ? focusableElements[focusableElements.length - 1]
      : focusableElements[index - 1];
  }
  return index === -1 || index >= focusableElements.length - 1
    ? focusableElements[0]
    : focusableElements[index + 1];
}
