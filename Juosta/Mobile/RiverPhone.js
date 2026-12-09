(() => {
  const watched = new WeakSet();
  const create = (doc, tag, text, className) => {
    const element = doc.createElement(tag);
    if (text) element.textContent = text;
    if (className) element.className = className;
    return element;
  };
  function addPeriodPicker(doc) {
    const index = doc.querySelector('.journal-layout .period-index');
    if (!index || index.classList.contains('jp-has-period-picker')) return;
    const periods = [...index.querySelectorAll('button.period-link')];
    const current = periods.findIndex(button => button.hasAttribute('aria-current'));
    if (current < 0) return;
    const picker = create(doc, 'select', '', 'jp-period-picker');
    picker.setAttribute('aria-label', 'Journal period');
    periods.forEach((button, i) => {
      const year = button.closest('[data-year]')?.dataset.year;
      const period = button.textContent.trim();
      const label = year && !period.includes(year) ? period + ' · ' + year : period;
      const option = create(doc, 'option', label);
      option.value = String(i);
      picker.append(option);
    });
    picker.value = String(current);
    picker.addEventListener('change', () => {
      periods[Number(picker.value)]?.click();
      doc.querySelector('.jp-period-picker')?.focus({preventScroll:true});
    });
    index.prepend(picker);
    index.classList.add('jp-has-period-picker');
  }
  function showRecord(doc, group, title, fields) {
    const dialog = create(doc, 'dialog', '', 'jp-record');
    dialog.setAttribute('aria-label', title);
    const header = create(doc, 'header', '', 'dlghead');
    const done = create(doc, 'button', 'Done');
    done.type = 'button';
    done.addEventListener('click', () => dialog.close());
    header.append(create(doc, 'h2', title), done);
    dialog.append(header, create(doc, 'p', fields.amount, 'jp-record-amount'));
    const details = create(doc, 'dl', '', 'jp-record-fields');
    for (const [label, value] of [['Date', fields.date], ['Category', group], ['Details', fields.note]]) {
      if (!value) continue;
      const row = create(doc, 'div');
      row.append(create(doc, 'dt', label), create(doc, 'dd', value));
      details.append(row);
    }
    dialog.append(details);
    dialog.addEventListener('close', () => dialog.remove(), {once:true});
    doc.body.append(dialog);
    dialog.showModal();
  }
  function adaptRows(doc) {
    for (const table of doc.querySelectorAll('.journalgroup .tablewrap > table:not([data-jp-records])')) {
      const tbody = table.tBodies[0];
      const rows = tbody && [...tbody.rows];
      if (!rows?.length || !rows.every(row => row.cells.length === 3 && row.cells[0].querySelector('strong'))) continue;
      const group = table.closest('.journalgroup').querySelector('h3')?.textContent;
      table.dataset.jpRecords = '';
      let previousDate;
      for (const row of rows) {
        const [name, date, value] = [...row.cells];
        const title = name.querySelector('strong');
        const fields = {date:date.textContent.trim(), amount:value.querySelector('strong')?.textContent.trim(), note:name.querySelector('small')?.textContent.trim()};
        if (fields.date && fields.date !== previousDate) {
          const divider = create(doc, 'tr', '', 'jp-journal-date');
          const cell = create(doc, 'th', fields.date);
          cell.colSpan = 3;
          divider.append(cell);
          row.before(divider);
          previousDate = fields.date;
        }
        if (!value.querySelector('button')) {
          const label = title.textContent.trim();
          const button = create(doc, 'button', label, 'jp-record-button');
          button.type = 'button';
          button.addEventListener('click', () => showRecord(doc, group, label, fields));
          title.replaceWith(button);
        }
      }
    }
  }
  function install(frame, changed) {
    let doc;
    try { doc = frame.contentDocument; } catch { return; }
    if (!doc?.querySelector('#ledger') || doc.getElementById('jp-river-style')) return;
    const style = create(doc, 'style', riverStyle);
    style.id = 'jp-river-style';
    doc.head.append(style);
    const refresh = () => {
      addPeriodPicker(doc);
      adaptRows(doc);
      const open = !!doc.querySelector('dialog[open]');
      if (open !== frame.hasAttribute('data-jp-sheet')) {
        frame.toggleAttribute('data-jp-sheet', open);
        changed();
      }
    };
    new MutationObserver(refresh).observe(doc.body, {
      childList:true, subtree:true, attributes:true, attributeFilter:['open']
    });
    refresh();
  }
  window.__juostaAdaptRiver = (frame, changed) => {
    if (watched.has(frame)) return;
    watched.add(frame);
    frame.addEventListener('load', () => {
      frame.removeAttribute('data-jp-sheet');
      install(frame, changed);
      changed();
    });
    install(frame, changed);
  };
})();
