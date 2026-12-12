'use strict';

/**
 * Mandarin (simplified) fallback templates. Same keys as en.js.
 * Wording is non-diagnostic and must always pass safety/safetyFilter.js.
 * Translations should be reviewed by a fluent speaker before UAT.
 */
module.exports = Object.freeze({
  language: 'zh',
  explanation: Object.freeze({
    low: '已完成的活动显示，所评估领域中的学习相关指标较低。',
    moderate: '已完成的活动显示，所评估领域中的学习相关指标为中等。',
    high: '已完成的活动显示，所评估领域中的学习相关指标较高。',
    inconclusive:
      '当前初步筛查结果尚不明确，因为已完成的活动资料不足以形成完整摘要。',
    caution:
      '当前初步筛查结果需要谨慎解读，因为任务过程中的表现模式可能影响可靠性。',
  }),
  recommendation: Object.freeze({
    low: '继续日常学习活动，并随时间观察孩子的发展。',
    moderate: '可与家长、教师、学校辅导员或教育支持人员讨论这些指标。',
    high: '如果疑虑持续，可考虑进一步观察并寻求合格专业人员的指导。',
    inconclusive: '请先完成或重新进行所有领域活动，再使用此摘要进行进一步讨论。',
    caution: '可在孩子准备好并清楚理解指示后，考虑重新进行这些活动。',
  }),
  disclaimer:
    '此结果仅为初步筛查指标，并非诊断，不能取代合格医疗、心理或教育专业人员的专业评估。',
});
