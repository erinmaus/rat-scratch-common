#ifdef PIXEL
#define rGrx(field) dFdx(field)
#define rGry(field) dFdy(field)
#else
#define rGrx(field) field##GradientX
#define rGry(field) field##GradientY
#endif
