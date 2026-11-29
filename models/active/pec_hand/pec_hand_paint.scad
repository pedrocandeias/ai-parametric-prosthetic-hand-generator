// Applies a colour with OpenSCAD's own color(). It lives in a separate file because
// pec_hand.scad replaces color() to make the fixed part colours of pechand.scad adjustable;
// modules of a file brought in with use<> still see the built-in one.
module pw_paint(c, alpha) { color(c, alpha) children(); }
