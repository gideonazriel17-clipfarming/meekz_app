'use strict';

/**
 * English fallback templates.
 *
 * Keys (same in en.js, ms.js and zh.js):
 *   low | moderate | high | inconclusive  -> by overall indicator
 *   caution                               -> reliability flag is "caution"
 * (An "invalid" reliability flag uses the "inconclusive" text.)
 *
 * Wording is non-diagnostic and must always pass safety/safetyFilter.js.
 * The AI never writes these; they are the guaranteed fallback.
 */
module.exports = Object.freeze({
  language: 'en',
  explanation: Object.freeze({
    low: 'Completed activities currently show low learning-related indicators across the assessed domains.',
    moderate:
      'Completed activities currently show moderate learning-related indicators across the assessed domains.',
    high: 'Completed activities currently show high learning-related indicators across the assessed domains.',
    inconclusive:
      'This preliminary screening result is inconclusive because there is not enough completed activity data for a full summary.',
    caution:
      'This preliminary screening result should be read with caution because task patterns may have affected reliability.',
  }),
  recommendation: Object.freeze({
    low: 'Continue everyday learning activities and monitor progress over time.',
    moderate:
      'Discuss these indicators with a parent, teacher, school counsellor, or educational support personnel.',
    high: 'Consider further observation and guidance from a qualified professional if concerns continue.',
    inconclusive:
      'Complete or repeat all domains before using this summary for further discussion.',
    caution:
      'Consider repeating the activities when the child is ready and the instructions are clearly understood.',
  }),
  disclaimer:
    'This result is a preliminary screening indicator only. It is not a diagnosis and should not replace professional assessment by qualified medical, psychological, or educational professionals.',
});
