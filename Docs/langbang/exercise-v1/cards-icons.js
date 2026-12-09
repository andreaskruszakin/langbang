  /* Card suits: what kind of word a card holds. Same hand as the rest. */
  ICONS.food = { label: 'Food', where: 'Word card suit', draw: function (p) {
    p.add(arc(12, 11, 8.6, 90, 270, 40));
    p.stroke(line([8.6, 20.6], [15.4, 20.6]), { always: true, taper: [0.7, 0.7] });
    p.stroke(line([12, 8], [12, 4.6]), { always: true, taper: [1.0, 0.3], caps: [0.4, 1] });
    p.dot([12, 2.6], 0.5);
  } };
  ICONS.place = { label: 'Place', where: 'Word card suit', draw: function (p) {
    p.add(circle([12, 9.4], 6.6));
    p.shape([[6.2, 12.2], [17.8, 12.2], [12, 21.8]], { rk: 0.5 });
    p.dot([12, 9.4], 1.2, true);
  } };
  ICONS.thing = { label: 'Thing', where: 'Word card suit', draw: function (p) {
    p.shape([[12, 2.8], [20.6, 9.6], [12, 21.4], [3.4, 9.6]], { rk: 0.9 });
    p.stroke(line([3.4, 9.6], [20.6, 9.6]), { always: true, taper: [0.34, 0.34], caps: [0, 0], cut: true });
  } };
  /* Card statuses: a token, a gem, a star, a crown. Earned in that order. */
  ICONS.st1 = { label: 'Common', where: 'Word card status', draw: function (p) {
    p.add(circle([12, 12], 8.4)); p.add(circle([12, 12], 5.2), true); p.dot([12, 12], 2.3);
  } };
  ICONS.st2 = { label: 'Rare', where: 'Word card status', draw: function (p) {
    p.shape([[12, 2.6], [20.8, 9.4], [12, 21.6], [3.2, 9.4]], { rk: 0.9 });
    p.stroke(line([3.2, 9.4], [20.8, 9.4]), { always: true, taper: [0.36, 0.36], caps: [0, 0], cut: true });
    p.stroke(line([12, 9.4], [12, 21.6]), { always: true, taper: [0.3, 0.1], caps: [0, 0], cut: true });
  } };
  ICONS.st3 = { label: 'Epic', where: 'Word card status', draw: function (p) {
    var v = []; for (var i = 0; i < 10; i++) v.push(polar(12, 12.6, i % 2 ? 4.5 : 10.4, i * 36));
    p.shape(v, { rk: 0.7 });
  } };
  ICONS.st4 = { label: 'Legendary', where: 'Word card status', draw: function (p) {
    p.shape([[3.4, 8.6], [8, 12.4], [12, 5.4], [16, 12.4], [20.6, 8.6], [18.8, 19.8], [5.2, 19.8]], { rk: 0.6 });
    p.stroke(line([5.6, 16.4], [18.4, 16.4]), { always: true, taper: [0.34, 0.34], caps: [0, 0], cut: true });
    p.dot([3.2, 6.2], 0.9); p.dot([12, 3], 0.9); p.dot([20.8, 6.2], 0.9);
  } };
  /* Word drawings: one picture per word, in place of a photo. */
  ICONS.w_oishii = { label: 'Delicious', where: 'Word card art', draw: function (p) {
    p.add(circle([12, 12], 9.8)); p.add(circle([12, 12], 8.3), true);
    p.stroke(arc(8.4, 10.8, 1.9, -72, 72, 20), { always: true, taper: [0.55, 0.55] });
    p.stroke(arc(15.6, 10.8, 1.9, -72, 72, 20), { always: true, taper: [0.55, 0.55] });
    p.stroke(arc(12, 11.6, 5.2, 108, 252, 30), { always: true, taper: [0.6, 0.6] });
    p.add(circle([15.4, 16.2], 1.75));
  } };
  ICONS.w_saikou = { label: 'The best', where: 'Word card art', draw: function (p) {
    p.shape([[2.4, 20.6], [10.4, 7.4], [14, 13], [16.2, 10.2], [21.6, 20.6]], { rk: 0.6 });
    p.stroke(line([10.4, 8], [10.4, 2.4]), { always: true, taper: [0.42, 0.42] });
    p.shape([[10.4, 2.2], [15.6, 3.8], [10.4, 5.6]], { rk: 0.3 });
  } };
  ICONS.w_karaage = { label: 'Fried chicken', where: 'Word card art', draw: function (p) {
    p.add(circle([9.6, 9.8], 6.8)); p.add(circle([4.4, 4.8], 2.7), true);
    p.stroke(line([13.6, 13.8], [18.6, 18.8]), { always: true, taper: [1.5, 0.95], caps: [0, 1] });
    p.dot([17.5, 21], 1.3); p.dot([20.8, 17.7], 1.3);
  } };
  ICONS.w_kuukan = { label: 'Space', where: 'Word card art', draw: function (p) {
    var v = []; for (var i = 0; i < 6; i++) v.push(polar(12, 12, 10, i * 60));
    p.shape(v, { rk: 0.6 });
    [60, 180, 300].forEach(function (a) { p.stroke(line([12, 12], polar(12, 12, 10, a)), { always: true, taper: [0.36, 0.36], caps: [1, 0], cut: true }); });
  } };
  ICONS.w_taberu = { label: 'To eat', where: 'Word card art', draw: function (p) {
    p.add([[12.2, 12]].concat(arc(10.6, 12, 9.4, 132, 408, 64)));
    p.dot([10.2, 7], 1.15, true);
    p.dot([20.4, 12], 1.3);
  } };
  ICONS.w_shiomusubi = { label: 'Salt rice ball', where: 'Word card art', draw: function (p) {
    p.shape([[12, 2.6], [22.2, 20.2], [1.8, 20.2]], { rk: 3.4 });
    p.shape([[8.2, 13.8], [15.8, 13.8], [15.8, 21], [8.2, 21]], { rk: 0.5, cut: true });
    p.dot([4.6, 5.4], 0.6); p.dot([19.2, 4.2], 0.6); p.dot([21.4, 8.4], 0.5);
  } };
  ICONS.w_akogare = { label: 'Longing', where: 'Word card art', draw: function (p) {
    p.stroke(line([7.5, 5], [12, 15.6]), { always: true, taper: [3.3, 0.5], caps: [1, 1] });
    p.stroke(line([16.5, 5], [12, 15.6]), { always: true, taper: [3.3, 0.5], caps: [1, 1] });
    p.stroke(cubic([12, 15.8], [10.2, 17.6], [14, 19.2], [12, 22]), { always: true, taper: [0.42, 0.3] });
  } };
  ICONS.w_gohan = { label: 'Rice', where: 'Word card art', draw: function (p) {
    p.add(arc(12, 13.2, 9, 90, 270, 40));
    p.add(arc(12, 13.2, 6.6, 270, 450, 30));
    p.stroke(line([2.6, 13.2], [21.4, 13.2]), { always: true, taper: [0.42, 0.42], caps: [0, 0], cut: true });
    p.stroke(line([8.6, 21.8], [15.4, 21.8]), { always: true, taper: [0.7, 0.7] });
    p.stroke(cubic([9.4, 5], [8.2, 3.8], [10.4, 2.8], [9.2, 1.4]), { always: true, taper: [0.4, 0.2] });
    p.stroke(cubic([14.6, 5], [13.4, 3.8], [15.6, 2.8], [14.4, 1.4]), { always: true, taper: [0.4, 0.2] });
  } };
