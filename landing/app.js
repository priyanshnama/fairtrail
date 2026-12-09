(function () {
  'use strict';

  var dlg = document.getElementById('survey');
  var form = document.getElementById('survey-form');
  var body = document.getElementById('survey-body');
  var done = document.getElementById('survey-done');
  var errEl = document.getElementById('survey-error');
  var submitBtn = document.getElementById('survey-submit');
  var started = false;

  document.getElementById('year').textContent = new Date().getFullYear();

  // Anonymous event counting: no cookies, no identifiers.
  function track(name, detail) {
    try {
      var data = JSON.stringify({ event: name, detail: detail || '' });
      if (!(navigator.sendBeacon && navigator.sendBeacon('/api/event', new Blob([data], { type: 'application/json' })))) {
        fetch('/api/event', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: data, keepalive: true });
      }
    } catch (e) { /* tracking must never break the page */ }
  }

  track('view');

  function openSurvey(source, plan) {
    track(plan ? 'price_click' : 'cta_click', plan || source);
    if (plan) {
      var map = { free: 'free', single: 'single', pro: 'pro_monthly' };
      var radio = form.querySelector('input[name="price"][value="' + map[plan] + '"]');
      if (radio) radio.checked = true;
    }
    if (typeof dlg.showModal === 'function') dlg.showModal(); else dlg.setAttribute('open', '');
    if (!started) { started = true; track('survey_start', source); }
  }

  document.querySelectorAll('[data-open-survey]').forEach(function (el) {
    el.addEventListener('click', function () { openSurvey(el.dataset.source, el.dataset.plan); });
  });

  document.querySelectorAll('[data-close]').forEach(function (el) {
    el.addEventListener('click', function () { dlg.close ? dlg.close() : dlg.removeAttribute('open'); });
  });

  // Click on the backdrop closes the dialog.
  dlg.addEventListener('click', function (e) { if (e.target === dlg) dlg.close(); });

  form.addEventListener('submit', function (e) {
    e.preventDefault();
    errEl.hidden = true;

    var fd = new FormData(form);
    var email = String(fd.get('email') || '').trim();
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      errEl.textContent = 'Please enter a valid email address.';
      errEl.hidden = false;
      form.elements.email.focus();
      return;
    }

    var answers = {};
    fd.forEach(function (v, k) { answers[k] = String(v); });
    answers.email = email;

    submitBtn.disabled = true;
    submitBtn.textContent = 'Sending…';

    fetch('/api/submit', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(answers)
    }).then(function (r) {
      if (!r.ok) throw new Error('bad status ' + r.status);
      body.hidden = true;
      done.hidden = false;
    }).catch(function () {
      errEl.textContent = 'Something went wrong sending that. Please try again in a moment.';
      errEl.hidden = false;
      submitBtn.disabled = false;
      submitBtn.textContent = 'Join early access';
    });
  });
})();
