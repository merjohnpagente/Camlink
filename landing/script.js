(() => {
  const root = document.querySelector('[data-demo]');
  if (!root) return;

  const tabs = Array.from(root.querySelectorAll('[data-demo-tab]'));
  const panel = root.querySelector('#demo-panel');
  const title = root.querySelector('#demo-title');
  const text = root.querySelector('#demo-text');
  const timer = root.querySelector('#demo-timer');
  const camera = root.querySelector('#demo-camera');
  const lens = root.querySelector('#demo-lens');
  const feed = root.querySelector('#demo-feed');
  const badge = root.querySelector('#demo-badge');
  const controls = {
    talk: root.querySelector('[data-demo-ctl="talk"]'),
    record: root.querySelector('[data-demo-ctl="record"]'),
    switch: root.querySelector('[data-demo-ctl="switch"]'),
  };

  const states = {
    talk: {
      title: 'Talk back',
      text: 'Your microphone opens only while Talk is on. The camera phone plays your voice through its speaker.',
      camera: 'Mic on',
      lens: 'Rear',
      timer: '00:00',
      badge: 'Live',
    },
    record: {
      title: 'Record the stream',
      text: 'Recording is written on the viewer phone: the remote video and the audio you hear.',
      camera: 'Mic off',
      lens: 'Rear',
      timer: '00:12',
      badge: 'Rec',
    },
    switch: {
      title: 'Switch the lens',
      text: 'Switch asks the camera phone to change lens. The stream keeps running.',
      camera: 'Mic off',
      lens: 'Front',
      timer: '00:00',
      badge: 'Live',
    },
  };

  function select(name) {
    const state = states[name];
    if (!state) return;
    tabs.forEach((tab) => {
      const on = tab.dataset.demoTab === name;
      tab.setAttribute('aria-selected', String(on));
      tab.tabIndex = on ? 0 : -1;
    });
    panel.setAttribute('aria-labelledby', `tab-${name}`);
    title.textContent = state.title;
    text.textContent = state.text;
    camera.textContent = state.camera;
    lens.textContent = state.lens;
    timer.textContent = state.timer;
    badge.textContent = state.badge;
    feed.style.transform = name === 'switch' ? 'scaleX(-1)' : 'none';
    Object.entries(controls).forEach(([key, control]) => {
      control.setAttribute('aria-pressed', String(key === name));
    });
  }

  tabs.forEach((tab, index) => {
    tab.addEventListener('click', () => select(tab.dataset.demoTab));
    tab.addEventListener('keydown', (event) => {
      if (event.key !== 'ArrowRight' && event.key !== 'ArrowLeft') return;
      event.preventDefault();
      const step = event.key === 'ArrowRight' ? 1 : -1;
      const next = tabs[(index + step + tabs.length) % tabs.length];
      next.focus();
      select(next.dataset.demoTab);
    });
  });

  Object.values(controls).forEach((control) => {
    control.addEventListener('click', () => select(control.dataset.demoCtl));
  });
})();
