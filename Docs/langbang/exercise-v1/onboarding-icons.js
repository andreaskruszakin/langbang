  /* Onboarding icons. One hand only: tapered strokes and round dots, from the mark. */
  function miniBang(p, x, up, k) {
    var a = up ? [x, 4.6] : [x, 19.4], b = up ? [x, 14.2] : [x, 9.8], d = up ? [x, 19.2] : [x, 4.8];
    p.stroke(line(a, b), { always: true, taper: [1.75 * k, 0.6 * k], caps: [0.5, 1] });
    p.dot(d, 0.78 * k);
  }
  // How far along you are: one bang, then the mark itself, then three and four.
  [1, 2, 3, 4].forEach(function (n) {
    ICONS['lv' + n] = { label: 'Level ' + n, where: 'Onboarding, level question', draw: function (p) {
      var gap = n > 3 ? 4.9 : 5.6, k = n > 3 ? 0.82 : n > 2 ? 0.92 : 1, x0 = 12 - gap * (n - 1) / 2;
      for (var i = 0; i < n; i++) miniBang(p, x0 + gap * i, n === 1 || i % 2 === 1, k);
    } };
  });
  ICONS.trip = { label: 'A trip', where: 'Onboarding, why question', draw: function (p) {
    p.shape([[2.6, 10.4], [21.4, 2.8], [14.6, 21.2], [10.9, 13.6]], { rk: 0.5 });
    p.stroke(line([21.4, 2.8], [10.9, 13.6]), { always: true, taper: [0.16, 0.5], cut: true });
    p.dot([5, 19], 0.62);
  } };
  ICONS.anime = { label: 'Anime', where: 'Onboarding, why question', draw: function (p) {
    var c = [10.6, 13];
    [[0, 8.8], [90, 7], [180, 8.8], [270, 7]].forEach(function (a) {
      p.stroke(line(c, polar(c[0], c[1], a[1], a[0])), { always: true, taper: [1.9, 0.12], caps: [0, 1] });
    });
    p.dot([19.4, 5], 0.8);
  } };
  ICONS.crush = { label: 'Someone special', where: 'Onboarding, why question', draw: function (p) {
    p.stroke(line([7.7, 7.6], [12, 19.8]), { always: true, taper: [3.25, 0.5], caps: [1, 1] });
    p.stroke(line([16.3, 7.6], [12, 19.8]), { always: true, taper: [3.25, 0.5], caps: [1, 1] });
  } };
  ICONS.work = { label: 'Work', where: 'Onboarding, why question', draw: function (p) {
    p.shape([[3, 8.2], [21, 8.2], [21, 19.8], [3, 19.8]], { rk: 1.6 });
    p.stroke([[8.8, 8.2], [8.8, 4.6], [15.2, 4.6], [15.2, 8.2]], { always: true, taper: [0.62, 0.62], round: 1.4 });
    p.stroke(line([3, 13.2], [21, 13.2]), { always: true, taper: [0.36, 0.36], caps: [0, 0], cut: true });
    p.dot([12, 13.2], 1.2, true); p.dot([12, 13.2], 0.68);
  } };
  ICONS.quick = { label: 'A quickie', where: 'Onboarding, daily question', draw: function (p) {
    p.shape([[14.2, 2.2], [5, 13.6], [10.8, 13.6], [9.4, 21.8], [19, 9.8], [13, 9.8]], { rk: 0.55 });
  } };
  ICONS.session = { label: 'A proper session', where: 'Onboarding, daily question', draw: function (p) {
    p.stroke(arc(12, 12.4, 8.2, 26, 334, 72), { always: true, taper: [1.25, 0.42], caps: [1, 1] });
    p.stroke(line([12, 12.8], [12, 7.6]), { always: true, taper: [0.95, 0.5] });
    p.stroke(line([12, 12.8], [15.6, 14.9]), { always: true, taper: [0.95, 0.45] });
    p.dot([12, 4.2], 0.6);
  } };
  ICONS.night = { label: 'All night', where: 'Onboarding, daily question', draw: function (p) {
    p.add(circle([11, 12.8], 8.2)); p.add(circle([15.4, 9], 7.2), true);
    p.dot([18.2, 5.8], 0.72);
  } };
