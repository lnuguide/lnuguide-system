'use strict';

const {
  AssessmentValidationError,
  checkSubmissionEligibility,
  validateAnswers,
} = require('./_assessment_validation');

// The caller must verify the Firebase ID token before providing user, and must
// supply a trusted server clock and Firestore server timestamp.
async function saveFormResponse({ db, user, formId, versionNumber, answers, submit, now, serverTimestamp }) {
  if (!user || typeof user.uid !== 'string' || !user.uid || user.uid.includes('/') ||
      user.role !== 'student' || typeof formId !== 'string' ||
      !/^[A-Za-z0-9_-]{1,100}$/.test(formId) ||
      !Number.isSafeInteger(versionNumber) || versionNumber < 1 ||
      typeof submit !== 'boolean' || typeof now !== 'function' ||
      typeof serverTimestamp !== 'function') {
    throw new AssessmentValidationError('Response request is invalid.');
  }
  const formRef = db.collection('forms').doc(formId);
  const versionRef = formRef.collection('versions').doc(String(versionNumber));
  const studentRef = db.collection('students').doc(user.uid);
  const responseRef = versionRef.collection('responses').doc(user.uid);

  return db.runTransaction(async (tx) => {
    const [formSnapshot, versionSnapshot, studentSnapshot, responseSnapshot] =
      await Promise.all([
        tx.get(formRef), tx.get(versionRef), tx.get(studentRef), tx.get(responseRef),
      ]);
    if (!formSnapshot.exists || !versionSnapshot.exists || !studentSnapshot.exists) {
      throw new AssessmentValidationError('This form is not available.');
    }
    const form = formSnapshot.data();
    const version = versionSnapshot.data();
    if (form.archived === true || version.number !== versionNumber ||
        (form.kind === 'evaluation' && version.scoringEnabled !== false)) {
      throw new AssessmentValidationError('This form is not available.');
    }
    checkSubmissionEligibility({
      user, student: studentSnapshot.data(), form, version, now: now(),
    });
    if (responseSnapshot.exists && responseSnapshot.data().status === 'submitted') {
      throw new AssessmentValidationError('This version has already been submitted.');
    }
    const result = validateAnswers(version, answers, { requireComplete: submit });
    const response = {
      studentUid: user.uid,
      version: versionNumber,
      answers: submit ? result.effectiveAnswers : answers,
      status: submit ? 'submitted' : 'draft',
      answeredCount: result.answeredCount,
      questionCount: result.questionCount,
      updatedAt: serverTimestamp(),
      score: result.score,
      maxScore: result.maxScore,
    };
    if (submit) response.submittedAt = serverTimestamp();
    tx.set(responseRef, response);
    return {
      status: response.status,
      answeredCount: result.answeredCount,
      questionCount: result.questionCount,
      score: result.score,
      maxScore: result.maxScore,
    };
  });
}

module.exports = { saveFormResponse };
