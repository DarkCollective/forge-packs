\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ eqlib: an equation library over the qty, symbolic, solving and constants packs (MATH.md M5.6). The equations are
\ Forge's own selection of standard relations, with their own names, grouping and descriptions. Each cites a section of an
\ OpenStax textbook (openstax.org) or another free or public reference that treats the subject; no calculator's equation
\ library was used.
\
\   eqlib:list     ( topic:str -- str )                          the topics, or the equations of a topic
\   eqlib:search   ( query:str -- str )                          the equations that mention a word
\   eqlib:show     ( id:str -- str )                             one equation with its variables and source
\   eqlib:solve    ( id:str var:str -- str )                     solved for one variable, through solving:isolate
\   eqlib:evaluate ( values:str id:str var:str to:str -- str )   the value of one variable from the others
\
\ A row of the table is id|topic|title|equation|variables|holds when|source, and the variables are
\ name~unit~description[~constant] separated by ";". A unit is a coherent SI unit (or rad, or 1 for a plain number);
\ a variable with a constant takes its value from constants:lib when none is given.
IN: eqlib

\ ---- the table ----

MEMO: _table ( -- str )
  "kin-velocity|kinematics|Velocity under constant acceleration|v=v0+a*t|v~m/s~final velocity;v0~m/s~initial velocity;a~m/s^2~acceleration;t~s~time|the acceleration is constant and the motion is along a straight line|OpenStax University Physics Volume 1, section 3.4 Motion with Constant Acceleration
kin-displacement|kinematics|Displacement from time|s=v0*t+a*t^2/2|s~m~displacement;v0~m/s~initial velocity;t~s~time;a~m/s^2~acceleration|the acceleration is constant and the motion is along a straight line|OpenStax University Physics Volume 1, section 3.4 Motion with Constant Acceleration
kin-speed|kinematics|Velocity from displacement|v^2=v0^2+2*a*s|v~m/s~final velocity;v0~m/s~initial velocity;a~m/s^2~acceleration;s~m~displacement|the acceleration is constant and the motion is along a straight line|OpenStax University Physics Volume 1, section 3.4 Motion with Constant Acceleration
kin-average|kinematics|Displacement from the mean velocity|s=(v0+v)*t/2|s~m~displacement;v0~m/s~initial velocity;v~m/s~final velocity;t~s~time|the acceleration is constant and the motion is along a straight line|OpenStax University Physics Volume 1, section 3.4 Motion with Constant Acceleration
kin-fall|kinematics|Distance fallen from rest|h=g*t^2/2|h~m~distance fallen;g~m/s^2~acceleration of free fall~g_n;t~s~time|the body starts at rest, gravity is uniform and there is no air resistance|OpenStax University Physics Volume 1, section 3.5 Free Fall
kin-range|kinematics|Range of a projectile|R=v0^2*sin(2*theta)/g|R~m~horizontal range;v0~m/s~initial speed;theta~rad~launch angle above the horizontal;g~m/s^2~acceleration of free fall~g_n|level ground, uniform gravity and no air resistance|OpenStax University Physics Volume 1, section 4.3 Projectile Motion
kin-peak|kinematics|Greatest height of a projectile|H=v0^2*sin(theta)^2/(2*g)|H~m~greatest height;v0~m/s~initial speed;theta~rad~launch angle above the horizontal;g~m/s^2~acceleration of free fall~g_n|uniform gravity and no air resistance|OpenStax University Physics Volume 1, section 4.3 Projectile Motion
kin-flight|kinematics|Time of flight of a projectile|Tf=2*v0*sin(theta)/g|Tf~s~time of flight;v0~m/s~initial speed;theta~rad~launch angle above the horizontal;g~m/s^2~acceleration of free fall~g_n|the projectile lands at the height it left, uniform gravity and no air resistance|OpenStax University Physics Volume 1, section 4.3 Projectile Motion
kin-centripetal|kinematics|Centripetal acceleration|a=v^2/r|a~m/s^2~acceleration toward the centre;v~m/s~speed;r~m~radius of the circle|motion on a circle at constant speed|OpenStax University Physics Volume 1, section 4.4 Uniform and Nonuniform Circular Motion
kin-arc|kinematics|Arc length|s=r*theta|s~m~arc length;r~m~radius;theta~rad~angle turned|a circular path|OpenStax University Physics Volume 1, section 10.1 Rotational Variables
kin-rotation|kinematics|Angle under constant angular acceleration|theta=omega0*t+alpha*t^2/2|theta~rad~angle turned;omega0~rad/s~initial angular speed;t~s~time;alpha~rad/s^2~angular acceleration|the angular acceleration is constant|OpenStax University Physics Volume 1, section 10.2 Rotation with Constant Angular Acceleration
dyn-newton2|dynamics|Second law of motion|F=m*a|F~N~net force;m~kg~mass;a~m/s^2~acceleration|the mass is constant and the frame is inertial|OpenStax University Physics Volume 1, section 5.3 Newton's Second Law
dyn-friction|dynamics|Kinetic friction|f=mu*N|f~N~friction force;mu~1~coefficient of kinetic friction;N~N~normal force|dry surfaces sliding on each other|OpenStax University Physics Volume 1, section 6.2 Friction
dyn-incline|dynamics|Acceleration down a slope|a=g*(sin(theta)-mu*cos(theta))|a~m/s^2~acceleration down the slope;g~m/s^2~acceleration of free fall~g_n;theta~rad~angle of the slope~acute;mu~1~coefficient of kinetic friction|a body already sliding down a plane slope|OpenStax University Physics Volume 1, section 6.2 Friction
dyn-drag-terminal|dynamics|Terminal speed with drag|vt=sqrt(2*m*g/(rho*Cd*A))|vt~m/s~terminal speed;m~kg~mass;g~m/s^2~acceleration of free fall~g_n;rho~kg/m^3~density of the fluid;Cd~1~drag coefficient;A~m^2~area facing the flow|drag proportional to the square of the speed, buoyancy neglected|OpenStax University Physics Volume 1, section 6.4 Drag Force and Terminal Speed
dyn-gravitation|dynamics|Universal gravitation|F=G*m1*m2/r^2|F~N~attractive force;G~m^3/(kg*s^2)~gravitational constant~G_N;m1~kg~first mass;m2~kg~second mass;r~m~distance between the centres|point masses or spheres|OpenStax University Physics Volume 1, section 13.1 Newton's Law of Universal Gravitation
dyn-orbit-speed|dynamics|Speed in a circular orbit|v=sqrt(G*M/r)|v~m/s~orbital speed;G~m^3/(kg*s^2)~gravitational constant~G_N;M~kg~mass of the central body;r~m~radius of the orbit|a circular orbit about a much heavier body|OpenStax University Physics Volume 1, section 13.4 Satellite Orbits and Energy
dyn-orbit-period|dynamics|Period of a circular orbit|Tp=2*pi*sqrt(r^3/(G*M))|Tp~s~period of the orbit;r~m~radius of the orbit;G~m^3/(kg*s^2)~gravitational constant~G_N;M~kg~mass of the central body|a circular orbit about a much heavier body|OpenStax University Physics Volume 1, section 13.4 Satellite Orbits and Energy
dyn-momentum|dynamics|Momentum|p=m*v|p~kg*m/s~momentum;m~kg~mass;v~m/s~velocity|speeds far below that of light|OpenStax University Physics Volume 1, section 9.1 Linear Momentum
dyn-impulse|dynamics|Impulse of a constant force|J=F*t|J~N*s~impulse, the change of momentum;F~N~average force;t~s~time|F is the average force over the time t|OpenStax University Physics Volume 1, section 9.2 Impulse and Collisions
dyn-torque|dynamics|Torque|tau=r*F*sin(theta)|tau~N*m~torque about the pivot;r~m~distance from the pivot;F~N~force;theta~rad~angle between r and F|magnitude of the torque of one force|OpenStax University Physics Volume 1, section 10.6 Torque
dyn-hooke|dynamics|Force of a spring|F=k*x|F~N~size of the restoring force;k~N/m~spring constant;x~m~stretch or compression|within the elastic limit|OpenStax University Physics Volume 1, section 5.6 Common Forces
dyn-weight|dynamics|Weight|w=m*g|w~N~weight;m~kg~mass;g~m/s^2~acceleration of free fall~g_n|near the surface of the planet|OpenStax University Physics Volume 1, section 5.4 Mass and Weight
dyn-centripetal|dynamics|Centripetal force|F=m*v^2/r|F~N~net force toward the centre;m~kg~mass;v~m/s~speed;r~m~radius of the circle|motion on a circle at constant speed|OpenStax University Physics Volume 1, section 6.3 Centripetal Force
dyn-banked-curve|dynamics|Angle of an ideally banked curve|tan(theta)=v^2/(r*g)|theta~rad~angle of the bank~acute;v~m/s~speed;r~m~radius of the curve;g~m/s^2~acceleration of free fall~g_n|no sideways friction is needed|OpenStax University Physics Volume 1, section 6.3 Centripetal Force
dyn-drag|dynamics|Drag at high speed|Fd=Cd*rho*A*v^2/2|Fd~N~drag force;Cd~1~drag coefficient;rho~kg/m^3~density of the fluid;A~m^2~area facing the flow;v~m/s~speed|drag proportional to the square of the speed|OpenStax University Physics Volume 1, section 6.4 Drag Force and Terminal Speed
dyn-merge|dynamics|Speed after a perfectly inelastic collision|vf=(m1*v1+m2*v2)/(m1+m2)|vf~m/s~common velocity afterwards;m1~kg~first mass;v1~m/s~first velocity;m2~kg~second mass;v2~m/s~second velocity|the bodies stick together and no outside force acts|OpenStax University Physics Volume 1, section 9.4 Types of Collisions
dyn-elastic-first|dynamics|First body after an elastic collision|u1=((m1-m2)*v1+2*m2*v2)/(m1+m2)|u1~m/s~velocity of the first body afterwards;m1~kg~first mass;m2~kg~second mass;v1~m/s~velocity of the first body before;v2~m/s~velocity of the second body before|a head-on collision that keeps the kinetic energy|OpenStax University Physics Volume 1, section 9.4 Types of Collisions
dyn-elastic-second|dynamics|Second body after an elastic collision|u2=((m2-m1)*v2+2*m1*v1)/(m1+m2)|u2~m/s~velocity of the second body afterwards;m1~kg~first mass;m2~kg~second mass;v1~m/s~velocity of the first body before;v2~m/s~velocity of the second body before|a head-on collision that keeps the kinetic energy|OpenStax University Physics Volume 1, section 9.4 Types of Collisions
dyn-mass-centre|dynamics|Centre of mass of two bodies|xc=(m1*x1+m2*x2)/(m1+m2)|xc~m~position of the centre of mass;m1~kg~first mass;x1~m~position of the first body;m2~kg~second mass;x2~m~position of the second body|positions along one line|OpenStax University Physics Volume 1, section 9.6 Center of Mass
dyn-rocket|dynamics|Rocket equation|dv=u*ln(m0/m)|dv~m/s~gain of speed;u~m/s~exhaust speed relative to the rocket;m0~kg~mass at the start;m~kg~mass at the end|no gravity and no drag|OpenStax University Physics Volume 1, section 9.7 Rocket Propulsion
dyn-surface-gravity|dynamics|Gravity at a distance from a planet|g=G*M/r^2|g~m/s^2~acceleration of free fall;G~m^3/(kg*s^2)~gravitational constant~G_N;M~kg~mass of the planet;r~m~distance from its centre|outside a spherical body that does not turn|OpenStax University Physics Volume 1, section 13.2 Gravitation Near Earth's Surface
dyn-kepler|dynamics|Third law of Kepler|Tp^2=4*pi^2*a^3/(G*M)|Tp~s~period of the orbit;a~m~semi-major axis;G~m^3/(kg*s^2)~gravitational constant~G_N;M~kg~mass of the central body|an elliptical orbit about a much heavier body|OpenStax University Physics Volume 1, section 13.5 Kepler's Laws of Planetary Motion
rot-speed|rotation|Angular speed under constant angular acceleration|omega=omega0+alpha*t|omega~rad/s~final angular speed;omega0~rad/s~initial angular speed;alpha~rad/s^2~angular acceleration;t~s~time|the angular acceleration is constant|OpenStax University Physics Volume 1, section 10.2 Rotation with Constant Angular Acceleration
rot-speed-angle|rotation|Angular speed from the angle turned|omega^2=omega0^2+2*alpha*theta|omega~rad/s~final angular speed;omega0~rad/s~initial angular speed;alpha~rad/s^2~angular acceleration;theta~rad~angle turned|the angular acceleration is constant|OpenStax University Physics Volume 1, section 10.2 Rotation with Constant Angular Acceleration
rot-rim-speed|rotation|Speed of a point on a turning body|v=r*omega|v~m/s~speed along the circle;r~m~distance from the axis;omega~rad/s~angular speed|a rigid body turning about a fixed axis|OpenStax University Physics Volume 1, section 10.3 Relating Angular and Translational Quantities
rot-rim-acceleration|rotation|Tangential acceleration|a=r*alpha|a~m/s^2~acceleration along the circle;r~m~distance from the axis;alpha~rad/s^2~angular acceleration|a rigid body turning about a fixed axis|OpenStax University Physics Volume 1, section 10.3 Relating Angular and Translational Quantities
rot-newton2|rotation|Second law for rotation|tau=Ic*alpha|tau~N*m~net torque;Ic~kg*m^2~moment of inertia about the axis;alpha~rad/s^2~angular acceleration|a rigid body turning about a fixed axis|OpenStax University Physics Volume 1, section 10.7 Newton's Second Law for Rotation
rot-work|rotation|Work of a constant torque|W=tau*theta|W~J~work;tau~N*m~torque;theta~rad~angle turned|the torque is constant and along the axis|OpenStax University Physics Volume 1, section 10.8 Work and Power for Rotational Motion
rot-power|rotation|Power of a turning shaft|P=tau*omega|P~W~power;tau~N*m~torque;omega~rad/s~angular speed|the torque is along the axis|OpenStax University Physics Volume 1, section 10.8 Work and Power for Rotational Motion
rot-momentum|rotation|Angular momentum|Lz=Ic*omega|Lz~kg*m^2/s~angular momentum;Ic~kg*m^2~moment of inertia about the axis;omega~rad/s~angular speed|a rigid body turning about a fixed axis|OpenStax University Physics Volume 1, section 11.2 Angular Momentum
rot-conservation|rotation|Conservation of angular momentum|I1*omega1=I2*omega2|I1~kg*m^2~first moment of inertia;omega1~rad/s~first angular speed;I2~kg*m^2~second moment of inertia;omega2~rad/s~second angular speed|no net torque acts from outside|OpenStax University Physics Volume 1, section 11.3 Conservation of Angular Momentum
rot-parallel-axis|rotation|Parallel axis theorem|Ip=Ic+m*d^2|Ip~kg*m^2~moment of inertia about the parallel axis;Ic~kg*m^2~moment of inertia about the axis through the centre of mass;m~kg~mass;d~m~distance between the axes|the two axes are parallel|OpenStax University Physics Volume 1, section 10.5 Calculating Moments of Inertia
rot-rod-middle|rotation|Moment of inertia of a rod about its middle|Ic=m*L^2/12|Ic~kg*m^2~moment of inertia;m~kg~mass;L~m~length|a thin uniform rod, the axis across it|OpenStax University Physics Volume 1, section 10.5 Calculating Moments of Inertia
rot-rod-end|rotation|Moment of inertia of a rod about its end|Ic=m*L^2/3|Ic~kg*m^2~moment of inertia;m~kg~mass;L~m~length|a thin uniform rod, the axis across it|OpenStax University Physics Volume 1, section 10.5 Calculating Moments of Inertia
rot-disk|rotation|Moment of inertia of a disk or solid cylinder|Ic=m*r^2/2|Ic~kg*m^2~moment of inertia;m~kg~mass;r~m~radius|a uniform body turning about its own axis|OpenStax University Physics Volume 1, section 10.5 Calculating Moments of Inertia
rot-ball|rotation|Moment of inertia of a solid sphere|Ic=2*m*r^2/5|Ic~kg*m^2~moment of inertia;m~kg~mass;r~m~radius|a uniform sphere, the axis through its centre|OpenStax University Physics Volume 1, section 10.4 Moment of Inertia and Rotational Kinetic Energy
rot-shell|rotation|Moment of inertia of a thin spherical shell|Ic=2*m*r^2/3|Ic~kg*m^2~moment of inertia;m~kg~mass;r~m~radius|a thin uniform shell, the axis through its centre|OpenStax University Physics Volume 1, section 10.4 Moment of Inertia and Rotational Kinetic Energy
rot-rolling|rotation|Acceleration of a body rolling down a slope|a=g*sin(theta)/(1+Ic/(m*r^2))|a~m/s^2~acceleration of the centre;g~m/s^2~acceleration of free fall~g_n;theta~rad~angle of the slope~acute;Ic~kg*m^2~moment of inertia about the centre;m~kg~mass;r~m~radius|a round body rolling without slipping|OpenStax University Physics Volume 1, section 11.1 Rolling Motion
rot-precession|rotation|Precession of a gyroscope|omegap=r*m*g/(Ic*omega)|omegap~rad/s~angular speed of precession;r~m~distance from the pivot to the centre of mass;m~kg~mass;g~m/s^2~acceleration of free fall~g_n;Ic~kg*m^2~moment of inertia about the spin axis;omega~rad/s~angular speed of the spin|the spin is much faster than the precession|OpenStax University Physics Volume 1, section 11.4 Precession of a Gyroscope
en-kinetic|energy|Kinetic energy|K=m*v^2/2|K~J~kinetic energy;m~kg~mass;v~m/s~speed|speeds far below that of light|OpenStax University Physics Volume 1, section 7.2 Kinetic Energy
en-gravity|energy|Potential energy in uniform gravity|U=m*g*h|U~J~potential energy;m~kg~mass;g~m/s^2~acceleration of free fall~g_n;h~m~height above the reference level|the height is small beside the radius of the planet|OpenStax University Physics Volume 1, section 8.1 Potential Energy of a System
en-spring|energy|Energy stored in a spring|U=k*x^2/2|U~J~elastic potential energy;k~N/m~spring constant;x~m~stretch or compression|within the elastic limit|OpenStax University Physics Volume 1, section 8.1 Potential Energy of a System
en-work|energy|Work of a constant force|W=F*d*cos(theta)|W~J~work;F~N~force;d~m~distance moved;theta~rad~angle between force and motion|the force is constant and the path straight|OpenStax University Physics Volume 1, section 7.1 Work
en-power|energy|Average power|P=W/t|P~W~average power;W~J~work done;t~s~time|an average over the time t|OpenStax University Physics Volume 1, section 7.4 Power
en-rotation|energy|Kinetic energy of rotation|K=Ic*omega^2/2|K~J~kinetic energy;Ic~kg*m^2~moment of inertia about the axis;omega~rad/s~angular speed|a rigid body turning about a fixed axis|OpenStax University Physics Volume 1, section 10.4 Moment of Inertia and Rotational Kinetic Energy
en-escape|energy|Escape speed|v=sqrt(2*G*M/r)|v~m/s~escape speed;G~m^3/(kg*s^2)~gravitational constant~G_N;M~kg~mass of the body left;r~m~distance from its centre|no air resistance and no other bodies|OpenStax University Physics Volume 1, section 13.3 Gravitational Potential Energy and Total Energy
en-rest|energy|Rest energy|E=m*c^2|E~J~rest energy;m~kg~rest mass;c~m/s~speed of light in vacuum~c0|a body at rest|OpenStax University Physics Volume 3, section 5.9 Relativistic Energy
en-power-speed|energy|Power of a force on a moving body|P=F*v*cos(theta)|P~W~power;F~N~force;v~m/s~speed;theta~rad~angle between force and motion|the power at one moment|OpenStax University Physics Volume 1, section 7.4 Power
en-gravitation|energy|Potential energy of two masses|U=-G*m1*m2/r|U~J~potential energy, zero when far apart;G~m^3/(kg*s^2)~gravitational constant~G_N;m1~kg~first mass;m2~kg~second mass;r~m~distance between the centres|point masses or spheres|OpenStax University Physics Volume 1, section 13.3 Gravitational Potential Energy and Total Energy
en-orbit|energy|Total energy of a circular orbit|E=-G*m*M/(2*r)|E~J~total energy;G~m^3/(kg*s^2)~gravitational constant~G_N;m~kg~mass of the satellite;M~kg~mass of the central body;r~m~radius of the orbit|a circular orbit about a much heavier body|OpenStax University Physics Volume 1, section 13.4 Satellite Orbits and Energy
bm-inertia-rectangle|beams|Second moment of area of a rectangle|Ia=b*h^3/12|Ia~m^4~second moment of area;b~m~width;h~m~height in the direction of the load|bending about the axis through the centre|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Deformation Equations
bm-inertia-circle|beams|Second moment of area of a circle|Ia=pi*d^4/64|Ia~m^4~second moment of area;d~m~diameter|bending about an axis through the centre|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Deformation Equations
bm-inertia-tube|beams|Second moment of area of a round tube|Ia=pi*(do^4-di^4)/64|Ia~m^4~second moment of area;do~m~outer diameter;di~m~inner diameter|bending about an axis through the centre|Wolfram MathWorld, Area Moment of Inertia
bm-bending-stress|beams|Bending stress in a beam|sb=M*y/Ia|sb~Pa~bending stress;M~N*m~bending moment;y~m~distance from the neutral axis;Ia~m^4~second moment of area|a straight elastic beam|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stress Equations
bm-shear-rectangle|beams|Greatest shear stress in a rectangular beam|tau=3*V/(2*A)|tau~Pa~shear stress at the neutral axis;V~N~shear force;A~m^2~cross-section|an elastic beam of rectangular section|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stress Equations
bm-simple-centre|beams|Simple beam, load at the middle: deflection|dfl=P*L^3/(48*Ey*Ia)|dfl~m~deflection at the middle;P~N~load;L~m~span;Ey~Pa~modulus of elasticity;Ia~m^4~second moment of area|both ends rest on supports, bending only and a small deflection|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Deformation Equations
bm-simple-centre-moment|beams|Simple beam, load at the middle: moment|M=P*L/4|M~N*m~greatest bending moment, at the load;P~N~load;L~m~span|both ends rest on supports|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stress Equations
bm-simple-uniform|beams|Simple beam, uniform load: deflection|dfl=5*w*L^4/(384*Ey*Ia)|dfl~m~deflection at the middle;w~N/m~load per length;L~m~span;Ey~Pa~modulus of elasticity;Ia~m^4~second moment of area|both ends rest on supports, bending only and a small deflection|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Deformation Equations
bm-simple-uniform-moment|beams|Simple beam, uniform load: moment|M=w*L^2/8|M~N*m~greatest bending moment, at the middle;w~N/m~load per length;L~m~span|both ends rest on supports|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stress Equations
bm-simple-offset|beams|Simple beam, load anywhere: deflection at the load|dfl=P*a^2*b^2/(3*Ey*Ia*(a+b))|dfl~m~deflection under the load;P~N~load;a~m~distance from the left support;b~m~distance from the right support;Ey~Pa~modulus of elasticity;Ia~m^4~second moment of area|both ends rest on supports, bending only and a small deflection|US Air Force, Stress Analysis Manual (AFFDL-TR-69-42), chapter on beams
bm-simple-offset-moment|beams|Simple beam, load anywhere: moment|M=P*a*b/(a+b)|M~N*m~greatest bending moment, at the load;P~N~load;a~m~distance from the left support;b~m~distance from the right support|both ends rest on supports|US Air Force, Stress Analysis Manual (AFFDL-TR-69-42), chapter on beams
bm-simple-offset-reaction|beams|Simple beam, load anywhere: force on a support|R1=P*b/(a+b)|R1~N~force on the left support;P~N~load;a~m~distance from the left support;b~m~distance from the right support|both ends rest on supports|US Air Force, Stress Analysis Manual (AFFDL-TR-69-42), chapter on beams
bm-cantilever-end|beams|Cantilever, load at the end: deflection|dfl=P*L^3/(3*Ey*Ia)|dfl~m~deflection at the free end;P~N~load;L~m~length;Ey~Pa~modulus of elasticity;Ia~m^4~second moment of area|one end fixed and one free, bending only and a small deflection|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Deformation Equations
bm-cantilever-end-slope|beams|Cantilever, load at the end: slope|theta=P*L^2/(2*Ey*Ia)|theta~rad~slope at the free end;P~N~load;L~m~length;Ey~Pa~modulus of elasticity;Ia~m^4~second moment of area|one end fixed and one free, bending only and a small slope|US Air Force, Stress Analysis Manual (AFFDL-TR-69-42), chapter on beams
bm-cantilever-end-moment|beams|Cantilever, load at the end: moment|M=P*L|M~N*m~greatest bending moment, at the fixed end;P~N~load;L~m~length|one end fixed and one free|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stress Equations
bm-cantilever-uniform|beams|Cantilever, uniform load: deflection|dfl=w*L^4/(8*Ey*Ia)|dfl~m~deflection at the free end;w~N/m~load per length;L~m~length;Ey~Pa~modulus of elasticity;Ia~m^4~second moment of area|one end fixed and one free, bending only and a small deflection|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Deformation Equations
bm-cantilever-uniform-slope|beams|Cantilever, uniform load: slope|theta=w*L^3/(6*Ey*Ia)|theta~rad~slope at the free end;w~N/m~load per length;L~m~length;Ey~Pa~modulus of elasticity;Ia~m^4~second moment of area|one end fixed and one free, bending only and a small slope|US Air Force, Stress Analysis Manual (AFFDL-TR-69-42), chapter on beams
bm-cantilever-uniform-moment|beams|Cantilever, uniform load: moment|M=w*L^2/2|M~N*m~greatest bending moment, at the fixed end;w~N/m~load per length;L~m~length|one end fixed and one free|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stress Equations
bm-fixed-centre|beams|Beam fixed at both ends, load at the middle: deflection|dfl=P*L^3/(192*Ey*Ia)|dfl~m~deflection at the middle;P~N~load;L~m~span;Ey~Pa~modulus of elasticity;Ia~m^4~second moment of area|both ends clamped, bending only and a small deflection|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Deformation Equations
bm-fixed-centre-moment|beams|Beam fixed at both ends, load at the middle: moment|M=P*L/8|M~N*m~greatest bending moment, at the ends and the middle;P~N~load;L~m~span|both ends clamped|US Air Force, Stress Analysis Manual (AFFDL-TR-69-42), chapter on beams
bm-fixed-uniform|beams|Beam fixed at both ends, uniform load: deflection|dfl=w*L^4/(384*Ey*Ia)|dfl~m~deflection at the middle;w~N/m~load per length;L~m~span;Ey~Pa~modulus of elasticity;Ia~m^4~second moment of area|both ends clamped, bending only and a small deflection|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Deformation Equations
bm-fixed-uniform-moment|beams|Beam fixed at both ends, uniform load: moment|M=w*L^2/12|M~N*m~greatest bending moment, at the ends;w~N/m~load per length;L~m~span|both ends clamped|US Air Force, Stress Analysis Manual (AFFDL-TR-69-42), chapter on beams
bm-gyration|beams|Radius of gyration of a section|rg=sqrt(Ia/A)|rg~m~radius of gyration;Ia~m^4~second moment of area;A~m^2~cross-section|any section|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stability Equations
bm-column|beams|Buckling load of a long column|Pc=pi^2*Ey*Ia/(Kf*L)^2|Pc~N~load at which the column buckles;Ey~Pa~modulus of elasticity;Ia~m^4~least second moment of area;Kf~1~end factor: 1 for pinned ends, 0.5 for fixed ends, 2 for one free end;L~m~length|a long straight column that stays elastic|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stability Equations
bm-column-stress|beams|Buckling stress of a long column|sc=pi^2*Ey/(Kf*L/rg)^2|sc~Pa~stress at which the column buckles;Ey~Pa~modulus of elasticity;Kf~1~end factor: 1 for pinned ends, 0.5 for fixed ends, 2 for one free end;L~m~length;rg~m~least radius of gyration|a long straight column that stays elastic|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stability Equations
bm-eccentric|beams|Greatest stress of a short column with an offset load|sm=P/A+P*ecc*y/Ia|sm~Pa~greatest compressive stress;P~N~load;A~m^2~cross-section;ecc~m~distance of the load from the centre;y~m~distance from the centre to the edge;Ia~m^4~second moment of area|a column too short to bend much|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stress Equations
st-normal|stress|Tensile or compressive stress|sn=F/A|sn~Pa~stress;F~N~force normal to the section;A~m^2~cross-section|the force is spread evenly|OpenStax University Physics Volume 1, section 12.3 Stress, Strain, and Elastic Modulus
st-strain|stress|Strain|eps=dL/L0|eps~1~strain;dL~m~change of length;L0~m~original length|a uniform bar|OpenStax University Physics Volume 1, section 12.3 Stress, Strain, and Elastic Modulus
st-young|stress|Stress and strain|sn=Ey*eps|sn~Pa~stress;Ey~Pa~modulus of elasticity;eps~1~strain|within the proportional limit|OpenStax University Physics Volume 1, section 12.3 Stress, Strain, and Elastic Modulus
st-stretch|stress|Stretch of a loaded bar|dL=F*L0/(A*Ey)|dL~m~change of length;F~N~force along the bar;L0~m~original length;A~m^2~cross-section;Ey~Pa~modulus of elasticity|within the proportional limit|OpenStax University Physics Volume 1, section 12.3 Stress, Strain, and Elastic Modulus
st-shear|stress|Shear stress and shear strain|tau=Gs*gam|tau~Pa~shear stress;Gs~Pa~shear modulus;gam~1~shear strain|within the proportional limit|OpenStax University Physics Volume 1, section 12.3 Stress, Strain, and Elastic Modulus
st-bulk|stress|Compression under pressure|dp=-B*dV/V0|dp~Pa~change of pressure;B~Pa~bulk modulus;dV~m^3~change of volume, negative for a compression;V0~m^3~original volume|a small change|OpenStax University Physics Volume 1, section 12.3 Stress, Strain, and Elastic Modulus
st-thermal|stress|Thermal stress of a clamped bar|sn=al*Ey*dT|sn~Pa~stress;al~1/K~coefficient of linear expansion;Ey~Pa~modulus of elasticity;dT~K~change of temperature|the bar cannot change its length|OpenStax University Physics Volume 2, section 1.3 Thermal Expansion
st-shear-modulus|stress|Shear modulus from the other elastic constants|Gs=Ey/(2*(1+nu))|Gs~Pa~shear modulus;Ey~Pa~modulus of elasticity;nu~1~Poisson ratio|a material with the same properties in all directions|MIT OpenCourseWare 22.314J, Note L.4 Introduction to Structural Mechanics, section 2.1 Generalized Hooke's Law
st-polar-circle|stress|Polar moment of area of a round shaft|Jp=pi*(do^4-di^4)/32|Jp~m^4~polar moment of area;do~m~outer diameter;di~m~inner diameter, 0 for a solid shaft|a round shaft or tube|Wolfram MathWorld, Area Moment of Inertia
st-torsion|stress|Shear stress of a twisted shaft|tau=Tq*r/Jp|tau~Pa~shear stress at the radius r;Tq~N*m~torque;r~m~distance from the axis;Jp~m^4~polar moment of area|an elastic round shaft|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Stress Equations
st-twist|stress|Twist of a shaft|theta=Tq*L/(Jp*Gs)|theta~rad~angle of twist;Tq~N*m~torque;L~m~length;Jp~m^4~polar moment of area;Gs~Pa~shear modulus|an elastic round shaft|USDA Forest Products Laboratory, Wood Handbook (FPL-GTR-282), chapter 9, Deformation Equations
st-hoop|stress|Hoop stress of a thin cylinder|sh=p*r/tw|sh~Pa~stress around the cylinder;p~Pa~pressure inside, above that outside;r~m~radius;tw~m~wall thickness|a wall that is thin beside the radius|US Air Force, Stress Analysis Manual (AFFDL-TR-69-42), section 8.3.1 Simple Thin Pressure Vessels
st-axial|stress|Axial stress of a thin closed cylinder|sa=p*r/(2*tw)|sa~Pa~stress along the cylinder;p~Pa~pressure inside, above that outside;r~m~radius;tw~m~wall thickness|a wall that is thin beside the radius and closed ends|US Air Force, Stress Analysis Manual (AFFDL-TR-69-42), section 8.3.1 Simple Thin Pressure Vessels
st-sphere|stress|Stress of a thin spherical vessel|sh=p*r/(2*tw)|sh~Pa~stress in the wall;p~Pa~pressure inside, above that outside;r~m~radius;tw~m~wall thickness|a wall that is thin beside the radius|US Air Force, Stress Analysis Manual (AFFDL-TR-69-42), section 8.3.1 Simple Thin Pressure Vessels
st-principal-1|stress|Greater principal stress|s1=(sx+sy)/2+sqrt(((sx-sy)/2)^2+txy^2)|s1~Pa~greater principal stress;sx~Pa~normal stress along x;sy~Pa~normal stress along y;txy~Pa~shear stress|plane stress|MIT OpenCourseWare 22.314J, Note L.4 Introduction to Structural Mechanics, section 1.2 Principal Stresses, Planes and Directions
st-principal-2|stress|Lesser principal stress|s2=(sx+sy)/2-sqrt(((sx-sy)/2)^2+txy^2)|s2~Pa~lesser principal stress;sx~Pa~normal stress along x;sy~Pa~normal stress along y;txy~Pa~shear stress|plane stress|MIT OpenCourseWare 22.314J, Note L.4 Introduction to Structural Mechanics, section 1.2 Principal Stresses, Planes and Directions
st-max-shear|stress|Greatest shear stress in the plane|tm=sqrt(((sx-sy)/2)^2+txy^2)|tm~Pa~greatest shear stress;sx~Pa~normal stress along x;sy~Pa~normal stress along y;txy~Pa~shear stress|plane stress|MIT OpenCourseWare 22.314J, Note L.4 Introduction to Structural Mechanics, section 1.2 Principal Stresses, Planes and Directions
st-stress-sum|stress|Sum of the normal stresses|s1+s2=sx+sy|s1~Pa~greater principal stress;s2~Pa~lesser principal stress;sx~Pa~normal stress along x;sy~Pa~normal stress along y|plane stress: the sum is the same in every direction|MIT OpenCourseWare 22.314J, Note L.4 Introduction to Structural Mechanics, section 1.2 Principal Stresses, Planes and Directions
st-principal-shear|stress|Greatest shear stress from the principal stresses|tm=(s1-s2)/2|tm~Pa~greatest shear stress in the plane;s1~Pa~greater principal stress;s2~Pa~lesser principal stress|plane stress|MIT OpenCourseWare 22.314J, Note L.4 Introduction to Structural Mechanics, section 1.2 Principal Stresses, Planes and Directions
st-principal-angle|stress|Direction of the principal stresses|tan(2*theta)=2*txy/(sx-sy)|theta~rad~angle from x to a principal direction~acute;txy~Pa~shear stress;sx~Pa~normal stress along x;sy~Pa~normal stress along y|plane stress, sx not equal to sy|MIT OpenCourseWare 22.314J, Note L.4 Introduction to Structural Mechanics, section 1.2 Principal Stresses, Planes and Directions
st-plane-normal|stress|Normal stress on an inclined plane|sn=(sx+sy)/2+(sx-sy)*cos(2*theta)/2+txy*sin(2*theta)|sn~Pa~normal stress on the plane;sx~Pa~normal stress along x;sy~Pa~normal stress along y;theta~rad~angle from x to the normal of the plane~acute;txy~Pa~shear stress|plane stress|MIT OpenCourseWare 22.314J, Note L.4 Introduction to Structural Mechanics, section 1.2 Principal Stresses, Planes and Directions
st-von-mises|stress|Von Mises stress in the plane|sv=sqrt(s1^2-s1*s2+s2^2)|sv~Pa~equivalent stress, compared with the yield strength;s1~Pa~greater principal stress;s2~Pa~lesser principal stress|plane stress in a ductile material|MIT OpenCourseWare 22.314J, Note L.4 Introduction to Structural Mechanics, criteria of failure
fl-density|fluids|Density|rho=m/V|rho~kg/m^3~density;m~kg~mass;V~m^3~volume|a uniform body|OpenStax University Physics Volume 1, section 14.1 Fluids, Density, and Pressure
fl-pressure|fluids|Pressure of a force|pr=F/A|pr~Pa~pressure;F~N~force normal to the surface;A~m^2~area|the force is spread evenly|OpenStax University Physics Volume 1, section 14.1 Fluids, Density, and Pressure
fl-hydrostatic|fluids|Pressure at a depth|pr=p0+rho*g*h|pr~Pa~absolute pressure;p0~Pa~pressure at the surface;rho~kg/m^3~density of the fluid;g~m/s^2~acceleration of free fall~g_n;h~m~depth|a fluid at rest of constant density|OpenStax University Physics Volume 1, section 14.1 Fluids, Density, and Pressure
fl-buoyancy|fluids|Buoyant force|Fb=rho*g*V|Fb~N~buoyant force;rho~kg/m^3~density of the fluid;g~m/s^2~acceleration of free fall~g_n;V~m^3~volume of fluid displaced|a fluid at rest of constant density|OpenStax University Physics Volume 1, section 14.4 Archimedes' Principle and Buoyancy
fl-continuity|fluids|Continuity of flow|A1*v1=A2*v2|A1~m^2~first cross-section;v1~m/s~speed at the first;A2~m^2~second cross-section;v2~m/s~speed at the second|steady flow of an incompressible fluid|OpenStax University Physics Volume 1, section 14.5 Fluid Dynamics
fl-bernoulli|fluids|Bernoulli equation|p1+rho*v1^2/2+rho*g*y1=p2+rho*v2^2/2+rho*g*y2|p1~Pa~pressure at point 1;v1~m/s~speed at point 1;y1~m~height of point 1;p2~Pa~pressure at point 2;v2~m/s~speed at point 2;y2~m~height of point 2;rho~kg/m^3~density of the fluid;g~m/s^2~acceleration of free fall~g_n|steady, incompressible flow without viscosity, along a streamline|OpenStax University Physics Volume 1, section 14.6 Bernoulli's Equation
fl-poiseuille|fluids|Flow through a narrow pipe|Q=pi*r^4*dp/(8*eta*L)|Q~m^3/s~volume flow rate;r~m~inner radius;dp~Pa~pressure drop;eta~Pa*s~viscosity;L~m~length of the pipe|laminar flow of a Newtonian fluid in a round pipe|OpenStax University Physics Volume 1, section 14.7 Viscosity and Turbulence
fl-reynolds|fluids|Reynolds number of pipe flow|Re=2*rho*v*r/eta|Re~1~Reynolds number;rho~kg/m^3~density of the fluid;v~m/s~mean speed;r~m~inner radius;eta~Pa*s~viscosity|flow in a round pipe|OpenStax University Physics Volume 1, section 14.7 Viscosity and Turbulence
fl-stokes|fluids|Stokes drag on a sphere|Fd=6*pi*eta*r*v|Fd~N~drag force;eta~Pa*s~viscosity;r~m~radius of the sphere;v~m/s~speed|slow, laminar flow around a smooth sphere|OpenStax University Physics Volume 1, section 6.4 Drag Force and Terminal Speed
fl-hydraulic|fluids|Hydraulic press|F1/A1=F2/A2|F1~N~force on the first piston;A1~m^2~area of the first piston;F2~N~force on the second piston;A2~m^2~area of the second piston|an enclosed fluid at rest, pistons at one height|OpenStax University Physics Volume 1, section 14.3 Pascal's Principle and Hydraulics
fl-volume-flow|fluids|Volume flow rate|Q=A*v|Q~m^3/s~volume flow rate;A~m^2~cross-section;v~m/s~mean speed|steady flow|OpenStax University Physics Volume 1, section 14.5 Fluid Dynamics
fl-mass-flow|fluids|Mass flow rate|mdot=rho*A*v|mdot~kg/s~mass flow rate;rho~kg/m^3~density of the fluid;A~m^2~cross-section;v~m/s~mean speed|steady flow|OpenStax University Physics Volume 1, section 14.5 Fluid Dynamics
fl-torricelli|fluids|Speed of flow from a tank|v=sqrt(2*g*h)|v~m/s~speed at the opening;g~m/s^2~acceleration of free fall~g_n;h~m~depth of the opening|a wide open tank and no friction|OpenStax University Physics Volume 1, section 14.6 Bernoulli's Equation
fl-capillary|fluids|Rise in a narrow tube|h=2*gam*cos(theta)/(r*rho*g)|h~m~height of the column, negative for a fall;gam~N/m~surface tension;theta~rad~contact angle;r~m~radius of the tube;rho~kg/m^3~density of the liquid;g~m/s^2~acceleration of free fall~g_n|a narrow round tube|OpenStax Chemistry 2e, section 10.2 Properties of Liquids
fl-darcy|fluids|Head loss of a pipe|Hf=ff*L*v^2/(2*D*g)|Hf~m~head lost to friction;ff~1~Darcy friction factor;L~m~length of the pipe;v~m/s~mean speed;D~m~inner diameter;g~m/s^2~acceleration of free fall~g_n|steady flow that fills a round pipe|US Department of Energy, Fundamentals Handbook DOE-HDBK-1012/3-92, Fluid Flow, Head Loss
fl-minor-loss|fluids|Head loss of a fitting|Hf=Kl*v^2/(2*g)|Hf~m~head lost;Kl~1~loss coefficient of the fitting;v~m/s~mean speed;g~m/s^2~acceleration of free fall~g_n|steady flow through a bend, valve or fitting|US Department of Energy, Fundamentals Handbook DOE-HDBK-1012/3-92, Fluid Flow, Head Loss
fl-equivalent-length|fluids|Pipe length equal to a fitting|Leq=Kl*D/ff|Leq~m~length of straight pipe with the same loss;Kl~1~loss coefficient of the fitting;D~m~inner diameter;ff~1~Darcy friction factor|steady flow that fills a round pipe|US Department of Energy, Fundamentals Handbook DOE-HDBK-1012/3-92, Fluid Flow, Head Loss
fl-lift|fluids|Lift of a wing|Lf=Cl*rho*v^2*A/2|Lf~N~lift;Cl~1~lift coefficient;rho~kg/m^3~density of the air;v~m/s~speed;A~m^2~area of the wing|speeds well below that of sound|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Lift Equation
gf-mach|gas-flow|Mach number|Ma=v/a|Ma~1~Mach number;v~m/s~speed of the flow;a~m/s~speed of sound there|any flow of a gas|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Isentropic Flow
gf-sound|gas-flow|Speed of sound from the specific gas constant|a=sqrt(gamma*Rs*T)|a~m/s~speed of sound;gamma~1~ratio of the heat capacities;Rs~J/(kg*K)~specific gas constant, 287.05 J/(kg K) for air;T~K~absolute temperature|an ideal gas|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Isentropic Flow
gf-temperature|gas-flow|Temperature in isentropic flow|T/Tt=1/(1+(gamma-1)*Ma^2/2)|T~K~temperature in the flow;Tt~K~total temperature, where the gas is at rest;gamma~1~ratio of the heat capacities;Ma~1~Mach number|an ideal gas, reversible flow with no heat exchanged|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Isentropic Flow
gf-pressure|gas-flow|Pressure in isentropic flow|p/pt=(1+(gamma-1)*Ma^2/2)^(-gamma/(gamma-1))|p~Pa~pressure in the flow;pt~Pa~total pressure, where the gas is at rest;gamma~1~ratio of the heat capacities;Ma~1~Mach number|an ideal gas, reversible flow with no heat exchanged|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Isentropic Flow
gf-density|gas-flow|Density in isentropic flow|rho/rhot=(1+(gamma-1)*Ma^2/2)^(-1/(gamma-1))|rho~kg/m^3~density in the flow;rhot~kg/m^3~total density, where the gas is at rest;gamma~1~ratio of the heat capacities;Ma~1~Mach number|an ideal gas, reversible flow with no heat exchanged|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Isentropic Flow
gf-area|gas-flow|Area of a nozzle beside its throat|A/At=(2*(1+(gamma-1)*Ma^2/2)/(gamma+1))^((gamma+1)/(2*(gamma-1)))/Ma|A~m^2~cross-section where the Mach number is Ma;At~m^2~cross-section where the flow is sonic;gamma~1~ratio of the heat capacities;Ma~1~Mach number|an ideal gas, reversible flow with no heat exchanged|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Isentropic Flow
gf-choked|gas-flow|Greatest mass flow through a throat|mdot=At*pt*sqrt(gamma/(Rs*Tt))*((gamma+1)/2)^(-(gamma+1)/(2*(gamma-1)))|mdot~kg/s~mass flow rate;At~m^2~cross-section of the throat;pt~Pa~total pressure;gamma~1~ratio of the heat capacities;Rs~J/(kg*K)~specific gas constant;Tt~K~total temperature|the flow is sonic in the throat|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Mass Flow Choking
gf-shock-mach|gas-flow|Mach number behind a normal shock|M2^2=((gamma-1)*M1^2+2)/(2*gamma*M1^2-gamma+1)|M2~1~Mach number behind the shock;gamma~1~ratio of the heat capacities;M1~1~Mach number before the shock|an ideal gas and M1 above 1|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Normal Shock Wave
gf-shock-pressure|gas-flow|Pressure behind a normal shock|p2/p1=(2*gamma*M1^2-gamma+1)/(gamma+1)|p2~Pa~pressure behind the shock;p1~Pa~pressure before the shock;gamma~1~ratio of the heat capacities;M1~1~Mach number before the shock|an ideal gas and M1 above 1|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Normal Shock Wave
gf-shock-density|gas-flow|Density behind a normal shock|rho2/rho1=(gamma+1)*M1^2/((gamma-1)*M1^2+2)|rho2~kg/m^3~density behind the shock;rho1~kg/m^3~density before the shock;gamma~1~ratio of the heat capacities;M1~1~Mach number before the shock|an ideal gas and M1 above 1|NASA Glenn Research Center, Beginner's Guide to Aeronautics, Normal Shock Wave
gf-mach-cone|gas-flow|Angle of a shock cone|sin(theta)=vw/vs|theta~rad~half angle of the cone~acute;vw~m/s~speed of sound;vs~m/s~speed of the source|the source is faster than sound|OpenStax University Physics Volume 1, section 17.8 Shock Waves
ht-convection|heat-transfer|Heat carried by convection|P=h*A*dT|P~W~rate of heat flow;h~W/(m^2*K)~convection coefficient;A~m^2~area;dT~K~temperature difference between surface and fluid|steady flow of heat|US Department of Energy, Fundamentals Handbook DOE-HDBK-1012/2-92, Heat Transfer, Convection Heat Transfer
ht-layers|heat-transfer|Heat conduction through two layers|P=A*dT/(L1/k1+L2/k2)|P~W~rate of heat flow;A~m^2~area;dT~K~temperature difference across both layers;L1~m~thickness of the first layer;k1~W/(m*K)~conductivity of the first layer;L2~m~thickness of the second layer;k2~W/(m*K)~conductivity of the second layer|steady flow through layers in close contact|US Department of Energy, Fundamentals Handbook DOE-HDBK-1012/2-92, Heat Transfer, Conduction Heat Transfer
ht-cylinder|heat-transfer|Heat conduction through a pipe wall|P=2*pi*k*L*dT/ln(r2/r1)|P~W~rate of heat flow;k~W/(m*K)~thermal conductivity;L~m~length of the pipe;dT~K~temperature difference between the two faces;r2~m~outer radius;r1~m~inner radius|steady flow outward through a uniform wall|US Department of Energy, Fundamentals Handbook DOE-HDBK-1012/2-92, Heat Transfer, Conduction Heat Transfer
ht-log-mean|heat-transfer|Log mean temperature difference|dTm=(dT1-dT2)/ln(dT1/dT2)|dTm~K~log mean temperature difference;dT1~K~temperature difference at one end;dT2~K~temperature difference at the other end|a heat exchanger with constant specific heats; the two differences are not equal|US Department of Energy, Fundamentals Handbook DOE-HDBK-1012/2-92, Heat Transfer, Convection Heat Transfer
ht-exchanger|heat-transfer|Heat passed by a heat exchanger|P=Uo*A*dTm|P~W~rate of heat flow;Uo~W/(m^2*K)~overall heat transfer coefficient;A~m^2~area;dTm~K~log mean temperature difference|steady flow of heat|US Department of Energy, Fundamentals Handbook DOE-HDBK-1012/2-92, Heat Transfer, Convection Heat Transfer
ht-net-radiation|heat-transfer|Net power radiated to the surroundings|P=emis*sigma*A*(T1^4-T2^4)|P~W~net power lost;emis~1~emissivity;sigma~W/(m^2*K^4)~Stefan-Boltzmann constant~sigma_SB;A~m^2~area;T1~K~absolute temperature of the surface;T2~K~absolute temperature of the surroundings|a grey body in large surroundings|OpenStax University Physics Volume 2, section 1.6 Mechanisms of Heat Transfer
ht-cooling|heat-transfer|Newton law of cooling|T=Ta+(T0-Ta)*exp(-kc*t)|T~K~temperature after the time t;Ta~K~temperature of the surroundings;T0~K~temperature at the start;kc~1/s~cooling constant;t~s~time|the surroundings keep their temperature|OpenStax Algebra and Trigonometry 2e, section 6.7 Exponential and Logarithmic Models
ht-mixing|heat-transfer|Final temperature of a mixture|Tf=(m1*c1*T1+m2*c2*T2)/(m1*c1+m2*c2)|Tf~K~final temperature;m1~kg~first mass;c1~J/(kg*K)~first specific heat;T1~K~first temperature;m2~kg~second mass;c2~J/(kg*K)~second specific heat;T2~K~second temperature|no heat is lost and nothing changes phase|OpenStax University Physics Volume 2, section 1.4 Heat Transfer, Specific Heat, and Calorimetry
ht-volume-expansion|heat-transfer|Thermal expansion of a volume|dV=bet*V0*dT|dV~m^3~change of volume;bet~1/K~coefficient of volume expansion;V0~m^3~original volume;dT~K~change of temperature|a small change and a constant coefficient|OpenStax University Physics Volume 2, section 1.3 Thermal Expansion
th-ideal|gases-thermodynamics|Ideal gas law|p*V=n*R*T|p~Pa~absolute pressure;V~m^3~volume;n~mol~amount of gas;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature|a dilute gas|OpenStax University Physics Volume 2, section 2.1 Molecular Model of an Ideal Gas
th-combined|gases-thermodynamics|Combined gas law|p1*V1/T1=p2*V2/T2|p1~Pa~first pressure;V1~m^3~first volume;T1~K~first temperature;p2~Pa~second pressure;V2~m^3~second volume;T2~K~second temperature|a fixed amount of ideal gas|OpenStax University Physics Volume 2, section 2.1 Molecular Model of an Ideal Gas
th-kinetic|gases-thermodynamics|Mean kinetic energy of a molecule|K=3*kB*T/2|K~J~mean translational kinetic energy;kB~J/K~Boltzmann constant~k_B;T~K~absolute temperature|an ideal gas in equilibrium|OpenStax University Physics Volume 2, section 2.2 Pressure, Temperature, and RMS Speed
th-rms|gases-thermodynamics|Root mean square speed|vr=sqrt(3*R*T/M)|vr~m/s~root mean square speed;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature;M~kg/mol~molar mass|an ideal gas in equilibrium|OpenStax University Physics Volume 2, section 2.2 Pressure, Temperature, and RMS Speed
th-heat|gases-thermodynamics|Heat to change a temperature|Q=m*cs*dT|Q~J~heat added;m~kg~mass;cs~J/(kg*K)~specific heat;dT~K~change of temperature|no change of phase and a constant specific heat|OpenStax University Physics Volume 2, section 1.4 Heat Transfer, Specific Heat, and Calorimetry
th-latent|gases-thermodynamics|Heat of a change of phase|Q=m*Lh|Q~J~heat added or removed;m~kg~mass changing phase;Lh~J/kg~latent heat|at the temperature of the transition|OpenStax University Physics Volume 2, section 1.5 Phase Changes
th-expansion|gases-thermodynamics|Linear thermal expansion|dL=al*L0*dT|dL~m~change of length;al~1/K~coefficient of linear expansion;L0~m~original length;dT~K~change of temperature|a small change and a constant coefficient|OpenStax University Physics Volume 2, section 1.3 Thermal Expansion
th-conduction|gases-thermodynamics|Heat conduction through a slab|P=k*A*dT/d|P~W~rate of heat flow;k~W/(m*K)~thermal conductivity;A~m^2~area;dT~K~temperature difference;d~m~thickness|steady flow through a uniform slab|OpenStax University Physics Volume 2, section 1.6 Mechanisms of Heat Transfer
th-radiation|gases-thermodynamics|Power radiated by a surface|P=emis*sigma*A*T^4|P~W~radiated power;emis~1~emissivity;sigma~W/(m^2*K^4)~Stefan-Boltzmann constant~sigma_SB;A~m^2~area;T~K~absolute temperature|thermal radiation of a grey surface, the surroundings neglected|OpenStax University Physics Volume 2, section 1.6 Mechanisms of Heat Transfer
th-first-law|gases-thermodynamics|First law of thermodynamics|dU=Q-W|dU~J~change of internal energy;Q~J~heat added to the system;W~J~work done by the system|a closed system|OpenStax University Physics Volume 2, section 3.3 First Law of Thermodynamics
th-isothermal|gases-thermodynamics|Work of an isothermal expansion|W=n*R*T*ln(V2/V1)|W~J~work done by the gas;n~mol~amount of gas;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature;V1~m^3~initial volume;V2~m^3~final volume|a reversible isothermal change of an ideal gas|OpenStax University Physics Volume 2, section 3.4 Thermodynamic Processes
th-adiabatic|gases-thermodynamics|Adiabatic change of an ideal gas|p1*V1^gamma=p2*V2^gamma|p1~Pa~first pressure;V1~m^3~first volume;p2~Pa~second pressure;V2~m^3~second volume;gamma~1~ratio of the heat capacities|a reversible adiabatic change of an ideal gas|OpenStax University Physics Volume 2, section 3.6 Adiabatic Processes for an Ideal Gas
th-carnot|gases-thermodynamics|Efficiency of a Carnot engine|eff=1-Tc/Th|eff~1~efficiency;Tc~K~temperature of the cold reservoir;Th~K~temperature of the hot reservoir|a reversible engine between two reservoirs|OpenStax University Physics Volume 2, section 4.5 The Carnot Cycle
th-wien|gases-thermodynamics|Wien displacement law|lambda=b/T|lambda~m~wavelength of greatest emission;b~m*K~Wien displacement constant~b_wien;T~K~absolute temperature|a black body|OpenStax University Physics Volume 3, section 6.1 Blackbody Radiation
th-van-der-waals|gases-thermodynamics|Van der Waals equation|(p+a*n^2/V^2)*(V-n*b)=n*R*T|p~Pa~absolute pressure;a~Pa*m^6/mol^2~attraction constant of the gas;n~mol~amount of gas;V~m^3~volume;b~m^3/mol~volume constant of the gas;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature|a gas that is not quite ideal|OpenStax Chemistry 2e, section 9.6 Non-Ideal Gas Behavior
th-internal-energy|gases-thermodynamics|Internal energy of an ideal gas|U=dof*n*R*T/2|U~J~internal energy;dof~1~degrees of freedom of a molecule: 3 for one atom, 5 for two;n~mol~amount of gas;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature|an ideal gas in equilibrium|OpenStax University Physics Volume 2, section 2.3 Heat Capacity and Equipartition of Energy
th-heat-capacities|gases-thermodynamics|Molar heat capacities of an ideal gas|Cp=Cv+R|Cp~J/(mol*K)~molar heat capacity at constant pressure;Cv~J/(mol*K)~molar heat capacity at constant volume;R~J/(mol*K)~molar gas constant~R_gas|an ideal gas|OpenStax University Physics Volume 2, section 3.5 Heat Capacities of an Ideal Gas
th-most-probable|gases-thermodynamics|Most probable speed of a molecule|vp=sqrt(2*R*T/M)|vp~m/s~most probable speed;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature;M~kg/mol~molar mass|an ideal gas in equilibrium|OpenStax University Physics Volume 2, section 2.4 Distribution of Molecular Speeds
th-mean-speed|gases-thermodynamics|Mean speed of a molecule|va=sqrt(8*R*T/(pi*M))|va~m/s~mean speed;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature;M~kg/mol~molar mass|an ideal gas in equilibrium|OpenStax University Physics Volume 2, section 2.4 Distribution of Molecular Speeds
th-free-path|gases-thermodynamics|Mean free path|lam=kB*T/(4*sqrt(2)*pi*r^2*p)|lam~m~mean free path;kB~J/K~Boltzmann constant~k_B;T~K~absolute temperature;r~m~radius of a molecule;p~Pa~absolute pressure|a dilute gas of spherical molecules|OpenStax University Physics Volume 2, section 2.2 Pressure, Temperature, and RMS Speed
th-isobaric|gases-thermodynamics|Work at constant pressure|W=p*(V2-V1)|W~J~work done by the gas;p~Pa~absolute pressure;V2~m^3~final volume;V1~m^3~initial volume|the pressure stays constant|OpenStax University Physics Volume 2, section 3.2 Work, Heat, and Internal Energy
th-adiabatic-temperature|gases-thermodynamics|Temperature of an adiabatic change|T1*V1^(gamma-1)=T2*V2^(gamma-1)|T1~K~first temperature;V1~m^3~first volume;gamma~1~ratio of the heat capacities;T2~K~second temperature;V2~m^3~second volume|a reversible adiabatic change of an ideal gas|OpenStax University Physics Volume 2, section 3.6 Adiabatic Processes for an Ideal Gas
th-adiabatic-work|gases-thermodynamics|Work of an adiabatic expansion|W=(p1*V1-p2*V2)/(gamma-1)|W~J~work done by the gas;p1~Pa~first pressure;V1~m^3~first volume;p2~Pa~second pressure;V2~m^3~second volume;gamma~1~ratio of the heat capacities|a reversible adiabatic change of an ideal gas|OpenStax University Physics Volume 2, section 3.6 Adiabatic Processes for an Ideal Gas
th-engine|gases-thermodynamics|Efficiency of a heat engine|eff=1-Qc/Qh|eff~1~efficiency;Qc~J~heat given to the cold reservoir;Qh~J~heat taken from the hot reservoir|one or more whole cycles|OpenStax University Physics Volume 2, section 4.2 Heat Engines
th-refrigerator|gases-thermodynamics|Coefficient of performance of a refrigerator|Kr=Qc/W|Kr~1~coefficient of performance;Qc~J~heat taken from the cold space;W~J~work put in|one or more whole cycles|OpenStax University Physics Volume 2, section 4.3 Refrigerators and Heat Pumps
th-heat-pump|gases-thermodynamics|Coefficient of performance of a heat pump|Kp=Qh/W|Kp~1~coefficient of performance;Qh~J~heat given to the warm space;W~J~work put in|one or more whole cycles|OpenStax University Physics Volume 2, section 4.3 Refrigerators and Heat Pumps
th-carnot-refrigerator|gases-thermodynamics|Best performance of a refrigerator|Kr=Tc/(Th-Tc)|Kr~1~coefficient of performance;Tc~K~temperature of the cold space;Th~K~temperature of the warm space|a reversible refrigerator|OpenStax University Physics Volume 2, section 4.5 The Carnot Cycle
th-carnot-heat-pump|gases-thermodynamics|Best performance of a heat pump|Kp=Th/(Th-Tc)|Kp~1~coefficient of performance;Th~K~temperature of the warm space;Tc~K~temperature of the cold space|a reversible heat pump|OpenStax University Physics Volume 2, section 4.5 The Carnot Cycle
th-entropy|gases-thermodynamics|Entropy change at constant temperature|dS=Q/T|dS~J/K~change of entropy;Q~J~heat added;T~K~absolute temperature|a reversible change at one temperature|OpenStax University Physics Volume 2, section 4.6 Entropy
th-entropy-heating|gases-thermodynamics|Entropy change of heating|dS=m*cs*ln(T2/T1)|dS~J/K~change of entropy;m~kg~mass;cs~J/(kg*K)~specific heat;T2~K~final temperature;T1~K~initial temperature|a constant specific heat and no change of phase|OpenStax University Physics Volume 2, section 4.6 Entropy
th-entropy-states|gases-thermodynamics|Entropy from the number of microstates|S=kB*ln(Nm)|S~J/K~entropy;kB~J/K~Boltzmann constant~k_B;Nm~1~number of microstates|all the microstates are equally likely|OpenStax University Physics Volume 2, section 4.7 Entropy on a Microscopic Scale
th-effusion|gases-thermodynamics|Graham law of effusion|r1/r2=sqrt(M2/M1)|r1~mol/s~rate of the first gas;r2~mol/s~rate of the second gas;M2~kg/mol~molar mass of the second gas;M1~kg/mol~molar mass of the first gas|the same temperature and pressure|OpenStax Chemistry 2e, section 9.4 Effusion and Diffusion of Gases
es-force|electrostatics|Force on a charge in a field|F=q*Ef|F~N~force;q~C~charge;Ef~V/m~electric field|a small charge that does not disturb the field|OpenStax University Physics Volume 2, section 5.4 Electric Field
es-point-field|electrostatics|Field of a point charge|Ef=q/(4*pi*eps0*r^2)|Ef~V/m~electric field;q~C~charge;eps0~F/m~vacuum permittivity~eps0;r~m~distance|a point charge or outside a charged sphere, in vacuum|OpenStax University Physics Volume 2, section 5.4 Electric Field
es-line-field|electrostatics|Field of a long charged line|Ef=lam/(2*pi*eps0*r)|Ef~V/m~electric field;lam~C/m~charge per length;eps0~F/m~vacuum permittivity~eps0;r~m~distance from the line|a line that is long beside the distance, in vacuum|OpenStax University Physics Volume 2, section 6.3 Applying Gauss's Law
es-sheet-field|electrostatics|Field of a charged sheet|Ef=sig/(2*eps0)|Ef~V/m~electric field;sig~C/m^2~charge per area;eps0~F/m~vacuum permittivity~eps0|a flat sheet that is wide beside the distance, in vacuum|OpenStax University Physics Volume 2, section 6.3 Applying Gauss's Law
es-ring-field|electrostatics|Field on the axis of a charged ring|Ef=q*z/(4*pi*eps0*sqrt(z^2+r^2)^3)|Ef~V/m~electric field along the axis;q~C~charge;z~m~distance from the centre along the axis;eps0~F/m~vacuum permittivity~eps0;r~m~radius of the ring|an evenly charged thin ring in vacuum|OpenStax University Physics Volume 2, section 5.5 Calculating Electric Fields of Charge Distributions
es-point-potential|electrostatics|Potential of a point charge|V=q/(4*pi*eps0*r)|V~V~potential, zero when far away;q~C~charge;eps0~F/m~vacuum permittivity~eps0;r~m~distance|a point charge or outside a charged sphere, in vacuum|OpenStax University Physics Volume 2, section 7.3 Calculations of Electric Potential
es-pair-energy|electrostatics|Potential energy of two charges|U=q1*q2/(4*pi*eps0*r)|U~J~potential energy, zero when far apart;q1~C~first charge;q2~C~second charge;eps0~F/m~vacuum permittivity~eps0;r~m~distance between them|point charges at rest in vacuum|OpenStax University Physics Volume 2, section 7.1 Electric Potential Energy
es-uniform|electrostatics|Voltage across a uniform field|V=Ef*d|V~V~voltage;Ef~V/m~electric field;d~m~distance along the field|a uniform field|OpenStax University Physics Volume 2, section 7.2 Electric Potential and Potential Difference
es-accelerated|electrostatics|Speed of an accelerated charge|v=sqrt(2*q*V/m)|v~m/s~speed reached;q~C~charge;V~V~voltage passed;m~kg~mass|a start from rest and speeds far below that of light|OpenStax University Physics Volume 2, section 7.2 Electric Potential and Potential Difference
es-dipole-torque|electrostatics|Torque on an electric dipole|tau=pd*Ef*sin(theta)|tau~N*m~torque;pd~C*m~dipole moment;Ef~V/m~electric field;theta~rad~angle between dipole and field|a uniform field|OpenStax University Physics Volume 2, section 5.7 Electric Dipoles
es-energy-density|electrostatics|Energy density of an electric field|u=eps0*Ef^2/2|u~J/m^3~energy per volume;eps0~F/m~vacuum permittivity~eps0;Ef~V/m~electric field|a field in vacuum|OpenStax University Physics Volume 2, section 8.3 Energy Stored in a Capacitor
es-sphere-capacitor|electrostatics|Capacitance of a sphere|C=4*pi*eps0*r|C~F~capacitance;eps0~F/m~vacuum permittivity~eps0;r~m~radius|a sphere far from other conductors, in vacuum|OpenStax University Physics Volume 2, section 8.1 Capacitors and Capacitance
es-spherical-capacitor|electrostatics|Spherical capacitor|C=4*pi*eps0*r1*r2/(r2-r1)|C~F~capacitance;eps0~F/m~vacuum permittivity~eps0;r1~m~radius of the inner sphere;r2~m~radius of the outer sphere|two concentric spheres in vacuum|OpenStax University Physics Volume 2, section 8.1 Capacitors and Capacitance
es-cylindrical-capacitor|electrostatics|Cylindrical capacitor|C=2*pi*eps0*L/ln(r2/r1)|C~F~capacitance;eps0~F/m~vacuum permittivity~eps0;L~m~length;r2~m~radius of the outer cylinder;r1~m~radius of the inner cylinder|two coaxial cylinders that are long beside their radii, in vacuum|OpenStax University Physics Volume 2, section 8.1 Capacitors and Capacitance
el-ohm|circuits|Ohm law|V=I*R|V~V~voltage;I~A~current;R~ohm~resistance|an ohmic resistor|OpenStax University Physics Volume 2, section 9.4 Ohm's Law
el-power|circuits|Electric power|P=V*I|P~W~power;V~V~voltage;I~A~current|steady current|OpenStax University Physics Volume 2, section 9.5 Electrical Energy and Power
el-wire|circuits|Resistance of a wire|R=rho*L/A|R~ohm~resistance;rho~ohm*m~resistivity;L~m~length;A~m^2~cross-section|a uniform conductor at one temperature|OpenStax University Physics Volume 2, section 9.3 Resistivity and Resistance
el-series|circuits|Two resistors in series|R=R1+R2|R~ohm~equivalent resistance;R1~ohm~first resistance;R2~ohm~second resistance|the same current flows in both|OpenStax University Physics Volume 2, section 10.2 Resistors in Series and Parallel
el-parallel|circuits|Two resistors in parallel|1/R=1/R1+1/R2|R~ohm~equivalent resistance;R1~ohm~first resistance;R2~ohm~second resistance|the same voltage is across both|OpenStax University Physics Volume 2, section 10.2 Resistors in Series and Parallel
el-divider|circuits|Voltage divider|Vo=Vi*R2/(R1+R2)|Vo~V~output voltage across R2;Vi~V~input voltage;R1~ohm~upper resistance;R2~ohm~lower resistance|no current is drawn from the output|OpenStax University Physics Volume 2, section 10.2 Resistors in Series and Parallel
el-coulomb|circuits|Coulomb law|F=q1*q2/(4*pi*eps0*r^2)|F~N~force, positive for repulsion;q1~C~first charge;q2~C~second charge;eps0~F/m~vacuum permittivity~eps0;r~m~distance between them|point charges at rest in vacuum|OpenStax University Physics Volume 2, section 5.3 Coulomb's Law
el-capacitance|circuits|Capacitance|C=Q/V|C~F~capacitance;Q~C~charge on one plate;V~V~voltage|the two conductors carry equal and opposite charge|OpenStax University Physics Volume 2, section 8.1 Capacitors and Capacitance
el-plates|circuits|Parallel plate capacitor|C=kappa*eps0*A/d|C~F~capacitance;kappa~1~dielectric constant;eps0~F/m~vacuum permittivity~eps0;A~m^2~plate area;d~m~plate separation|the plates are wide beside their separation|OpenStax University Physics Volume 2, section 8.4 Capacitor with a Dielectric
el-capacitor-energy|circuits|Energy in a capacitor|U=C*V^2/2|U~J~stored energy;C~F~capacitance;V~V~voltage|a linear capacitor|OpenStax University Physics Volume 2, section 8.3 Energy Stored in a Capacitor
el-rc-charge|circuits|Charging a capacitor|V=V0*(1-exp(-t/(R*C)))|V~V~voltage on the capacitor;V0~V~source voltage;t~s~time;R~ohm~resistance;C~F~capacitance|the capacitor starts uncharged|OpenStax University Physics Volume 2, section 10.5 RC Circuits
el-rc-discharge|circuits|Discharging a capacitor|V=V0*exp(-t/(R*C))|V~V~voltage on the capacitor;V0~V~voltage at the start;t~s~time;R~ohm~resistance;C~F~capacitance|discharge through the resistor alone|OpenStax University Physics Volume 2, section 10.5 RC Circuits
el-inductor-energy|circuits|Energy in an inductor|U=L*Ic^2/2|U~J~stored energy;L~H~inductance;Ic~A~current|a linear inductor|OpenStax University Physics Volume 2, section 14.3 Energy in a Magnetic Field
el-reactance-l|circuits|Inductive reactance|XL=2*pi*f*L|XL~ohm~inductive reactance;f~Hz~frequency;L~H~inductance|sinusoidal steady state|OpenStax University Physics Volume 2, section 15.2 Simple AC Circuits
el-reactance-c|circuits|Capacitive reactance|XC=1/(2*pi*f*C)|XC~ohm~capacitive reactance;f~Hz~frequency;C~F~capacitance|sinusoidal steady state|OpenStax University Physics Volume 2, section 15.2 Simple AC Circuits
el-impedance|circuits|Impedance of a series RLC circuit|Z=sqrt(R^2+(XL-XC)^2)|Z~ohm~size of the impedance;R~ohm~resistance;XL~ohm~inductive reactance;XC~ohm~capacitive reactance|a series circuit in the sinusoidal steady state|OpenStax University Physics Volume 2, section 15.3 RLC Series Circuits with AC
el-resonance|circuits|Resonant frequency|f0=1/(2*pi*sqrt(L*C))|f0~Hz~resonant frequency;L~H~inductance;C~F~capacitance|an LC circuit, or the current resonance of a series RLC circuit|OpenStax University Physics Volume 2, section 15.5 Resonance in an AC Circuit
el-current|circuits|Current|I=Q/t|I~A~current;Q~C~charge passed;t~s~time|an average over the time t|OpenStax University Physics Volume 2, section 9.1 Electrical Current
el-drift|circuits|Drift speed of the charges in a wire|I=nq*q*A*vd|I~A~current;nq~1/m^3~carriers per volume;q~C~charge of a carrier~e_c;A~m^2~cross-section;vd~m/s~drift speed|a uniform conductor|OpenStax University Physics Volume 2, section 9.2 Model of Conduction in Metals
el-wire-temperature|circuits|Resistance at another temperature|R=R0*(1+al*dT)|R~ohm~resistance;R0~ohm~resistance at the reference temperature;al~1/K~temperature coefficient;dT~K~change of temperature|a moderate change of temperature|OpenStax University Physics Volume 2, section 9.3 Resistivity and Resistance
el-power-current|circuits|Power from current and resistance|P=I^2*R|P~W~power;I~A~current;R~ohm~resistance|an ohmic resistor|OpenStax University Physics Volume 2, section 9.5 Electrical Energy and Power
el-power-voltage|circuits|Power from voltage and resistance|P=V^2/R|P~W~power;V~V~voltage;R~ohm~resistance|an ohmic resistor|OpenStax University Physics Volume 2, section 9.5 Electrical Energy and Power
el-battery|circuits|Terminal voltage of a battery|V=emf-I*r|V~V~terminal voltage;emf~V~electromotive force;I~A~current drawn;r~ohm~internal resistance|steady current|OpenStax University Physics Volume 2, section 10.1 Electromotive Force
el-current-divider|circuits|Current divider|I1=It*R2/(R1+R2)|I1~A~current in R1;It~A~total current;R2~ohm~resistance of the other branch;R1~ohm~resistance of this branch|two resistors in parallel|OpenStax University Physics Volume 2, section 10.2 Resistors in Series and Parallel
el-capacitors-series|circuits|Two capacitors in series|1/C=1/C1+1/C2|C~F~equivalent capacitance;C1~F~first capacitance;C2~F~second capacitance|the same charge on both|OpenStax University Physics Volume 2, section 8.2 Capacitors in Series and in Parallel
el-capacitors-parallel|circuits|Two capacitors in parallel|C=C1+C2|C~F~equivalent capacitance;C1~F~first capacitance;C2~F~second capacitance|the same voltage is across both|OpenStax University Physics Volume 2, section 8.2 Capacitors in Series and in Parallel
el-rc-time|circuits|Time constant of an RC circuit|tau=R*C|tau~s~time constant;R~ohm~resistance;C~F~capacitance|one resistance and one capacitance|OpenStax University Physics Volume 2, section 10.5 RC Circuits
el-rl-time|circuits|Time constant of an RL circuit|tau=L/R|tau~s~time constant;L~H~inductance;R~ohm~resistance|one resistance and one inductance|OpenStax University Physics Volume 2, section 14.4 RL Circuits
el-rl-rise|circuits|Current rising in an inductor|I=V*(1-exp(-R*t/L))/R|I~A~current;V~V~source voltage;R~ohm~resistance;t~s~time;L~H~inductance|no current at the start|OpenStax University Physics Volume 2, section 14.4 RL Circuits
el-rl-decay|circuits|Current dying away in an inductor|I=I0*exp(-R*t/L)|I~A~current;I0~A~current at the start;R~ohm~resistance;t~s~time;L~H~inductance|the source is taken out of the circuit|OpenStax University Physics Volume 2, section 14.4 RL Circuits
el-rms|circuits|Root mean square of a sine wave|Vr=Vp/sqrt(2)|Vr~V~root mean square voltage;Vp~V~peak voltage|a sinusoidal voltage|OpenStax University Physics Volume 2, section 15.4 Power in an AC Circuit
el-ac-power|circuits|Average power of an AC circuit|P=Vr*Ir*cos(phi)|P~W~average power;Vr~V~root mean square voltage;Ir~A~root mean square current;phi~rad~phase angle between them~acute|sinusoidal steady state|OpenStax University Physics Volume 2, section 15.4 Power in an AC Circuit
el-phase|circuits|Phase angle of a series RLC circuit|tan(phi)=(XL-XC)/R|phi~rad~phase angle by which the voltage leads the current~acute;XL~ohm~inductive reactance;XC~ohm~capacitive reactance;R~ohm~resistance|a series circuit in the sinusoidal steady state|OpenStax University Physics Volume 2, section 15.3 RLC Series Circuits with AC
el-quality|circuits|Quality factor of a series RLC circuit|Qf=2*pi*f0*L/R|Qf~1~quality factor;f0~Hz~resonant frequency;L~H~inductance;R~ohm~resistance|a series circuit with a narrow resonance|OpenStax University Physics Volume 2, section 15.5 Resonance in an AC Circuit
el-bandwidth|circuits|Bandwidth of a series RLC circuit|df=R/(2*pi*L)|df~Hz~width of the resonance at half power;R~ohm~resistance;L~H~inductance|a series circuit with a narrow resonance|OpenStax University Physics Volume 2, section 15.5 Resonance in an AC Circuit
el-transformer|circuits|Voltages of a transformer|Vs/Vp=Ns/Np|Vs~V~secondary voltage;Vp~V~primary voltage;Ns~1~turns of the secondary;Np~1~turns of the primary|an ideal transformer|OpenStax University Physics Volume 2, section 15.6 Transformers
el-transformer-current|circuits|Currents of a transformer|Is/Ip=Np/Ns|Is~A~secondary current;Ip~A~primary current;Np~1~turns of the primary;Ns~1~turns of the secondary|an ideal transformer|OpenStax University Physics Volume 2, section 15.6 Transformers
mg-charge-force|magnetism|Magnetic force on a moving charge|F=q*v*B*sin(theta)|F~N~force;q~C~charge;v~m/s~speed;B~T~magnetic field;theta~rad~angle between motion and field|a uniform field|OpenStax University Physics Volume 2, section 11.2 Magnetic Fields and Lines
mg-wire-force|magnetism|Magnetic force on a wire|F=I*L*B*sin(theta)|F~N~force;I~A~current;L~m~length in the field;B~T~magnetic field;theta~rad~angle between wire and field|a straight wire in a uniform field|OpenStax University Physics Volume 2, section 11.4 Magnetic Force on a Current-Carrying Conductor
mg-orbit|magnetism|Radius of a charge circling in a field|r=m*v/(q*B)|r~m~radius;m~kg~mass;v~m/s~speed across the field;q~C~charge;B~T~magnetic field|a uniform field and speeds far below that of light|OpenStax University Physics Volume 2, section 11.3 Motion of a Charged Particle in a Magnetic Field
mg-orbit-period|magnetism|Period of a charge circling in a field|Tp=2*pi*m/(q*B)|Tp~s~period;m~kg~mass;q~C~charge;B~T~magnetic field|a uniform field and speeds far below that of light|OpenStax University Physics Volume 2, section 11.3 Motion of a Charged Particle in a Magnetic Field
mg-loop-torque|magnetism|Torque on a coil|tau=Nt*I*A*B*sin(theta)|tau~N*m~torque;Nt~1~number of turns;I~A~current;A~m^2~area of the coil;B~T~magnetic field;theta~rad~angle between the field and the normal of the coil|a flat coil in a uniform field|OpenStax University Physics Volume 2, section 11.5 Force and Torque on a Current Loop
mg-hall|magnetism|Hall voltage|VH=I*B/(nq*q*d)|VH~V~voltage across the strip;I~A~current;B~T~magnetic field;nq~1/m^3~carriers per volume;q~C~charge of a carrier~e_c;d~m~thickness of the strip along the field|a flat strip across the field|OpenStax University Physics Volume 2, section 11.6 The Hall Effect
mg-selector|magnetism|Speed passed by crossed fields|v=Ef/B|v~m/s~speed that is not deflected;Ef~V/m~electric field;B~T~magnetic field|the fields and the motion are at right angles|OpenStax University Physics Volume 2, section 11.6 The Hall Effect
mg-wire|magnetism|Field of a long straight wire|B=mu0*I/(2*pi*r)|B~T~magnetic field;mu0~N/A^2~vacuum permeability~mu0;I~A~current;r~m~distance from the wire|a wire that is long beside the distance, in vacuum|OpenStax University Physics Volume 2, section 12.2 Magnetic Field Due to a Thin Straight Wire
mg-parallel|magnetism|Force between parallel wires|fl=mu0*I1*I2/(2*pi*d)|fl~N/m~force per length, attractive for currents in one direction;mu0~N/A^2~vacuum permeability~mu0;I1~A~first current;I2~A~second current;d~m~distance between the wires|long straight wires in vacuum|OpenStax University Physics Volume 2, section 12.3 Magnetic Force between Two Parallel Currents
mg-loop|magnetism|Field at the centre of a loop|B=mu0*I/(2*r)|B~T~magnetic field;mu0~N/A^2~vacuum permeability~mu0;I~A~current;r~m~radius|one round turn in vacuum|OpenStax University Physics Volume 2, section 12.4 Magnetic Field of a Current Loop
mg-loop-axis|magnetism|Field on the axis of a loop|B=mu0*I*r^2/(2*sqrt(z^2+r^2)^3)|B~T~magnetic field;mu0~N/A^2~vacuum permeability~mu0;I~A~current;r~m~radius;z~m~distance from the centre along the axis|one round turn in vacuum|OpenStax University Physics Volume 2, section 12.4 Magnetic Field of a Current Loop
mg-solenoid|magnetism|Field inside a solenoid|B=mur*mu0*Nt*I/L|B~T~magnetic field;mur~1~relative permeability of the core, 1 for air;mu0~N/A^2~vacuum permeability~mu0;Nt~1~number of turns;I~A~current;L~m~length|a solenoid that is long beside its radius|OpenStax University Physics Volume 2, section 12.7 Magnetism in Matter
mg-toroid|magnetism|Field inside a toroid|B=mu0*Nt*I/(2*pi*r)|B~T~magnetic field;mu0~N/A^2~vacuum permeability~mu0;Nt~1~number of turns;I~A~current;r~m~distance from the centre of the ring|closely wound turns and an air core|OpenStax University Physics Volume 2, section 12.6 Solenoids and Toroids
mg-flux|magnetism|Magnetic flux|Phi=B*A*cos(theta)|Phi~Wb~magnetic flux;B~T~magnetic field;A~m^2~area;theta~rad~angle between the field and the normal of the area|a flat area in a uniform field|OpenStax University Physics Volume 2, section 13.1 Faraday's Law
mg-faraday|magnetism|Induced voltage|emf=-Nt*dPhi/t|emf~V~mean induced voltage;Nt~1~number of turns;dPhi~Wb~change of flux through one turn;t~s~time of the change|an average over the time t|OpenStax University Physics Volume 2, section 13.1 Faraday's Law
mg-motional|magnetism|Voltage of a moving rod|emf=B*L*v|emf~V~induced voltage;B~T~magnetic field;L~m~length of the rod;v~m/s~speed|the rod, the field and the motion are at right angles|OpenStax University Physics Volume 2, section 13.3 Motional Emf
mg-generator|magnetism|Peak voltage of a generator|emf=Nt*B*A*omega|emf~V~peak voltage;Nt~1~number of turns;B~T~magnetic field;A~m^2~area of the coil;omega~rad/s~angular speed|a flat coil turning in a uniform field|OpenStax University Physics Volume 2, section 13.6 Electric Generators and Back Emf
mg-self-induction|magnetism|Voltage of an inductor|emf=-L*dI/t|emf~V~mean voltage;L~H~inductance;dI~A~change of current;t~s~time of the change|an average over the time t|OpenStax University Physics Volume 2, section 14.2 Self-Inductance and Inductors
mg-mutual-induction|magnetism|Voltage induced in a second coil|emf=-Mi*dI/t|emf~V~mean voltage in the second coil;Mi~H~mutual inductance;dI~A~change of current in the first coil;t~s~time of the change|an average over the time t|OpenStax University Physics Volume 2, section 14.1 Mutual Inductance
mg-solenoid-inductance|magnetism|Inductance of a solenoid|L=mu0*Nt^2*A/len|L~H~inductance;mu0~N/A^2~vacuum permeability~mu0;Nt~1~number of turns;A~m^2~cross-section;len~m~length|a long solenoid with an air core|OpenStax University Physics Volume 2, section 14.2 Self-Inductance and Inductors
mg-toroid-inductance|magnetism|Inductance of a toroid|L=mu0*Nt^2*h*ln(r2/r1)/(2*pi)|L~H~inductance;mu0~N/A^2~vacuum permeability~mu0;Nt~1~number of turns;h~m~height;r2~m~outer radius;r1~m~inner radius|a rectangular section and an air core|OpenStax University Physics Volume 2, section 14.2 Self-Inductance and Inductors
mg-coaxial-inductance|magnetism|Inductance of a coaxial cable|L=mu0*len*ln(r2/r1)/(2*pi)|L~H~inductance;mu0~N/A^2~vacuum permeability~mu0;len~m~length;r2~m~radius of the outer conductor;r1~m~radius of the inner conductor|thin conductors with a nonmagnetic filling|OpenStax University Physics Volume 2, section 14.3 Energy in a Magnetic Field
mg-energy-density|magnetism|Energy density of a magnetic field|u=B^2/(2*mu0)|u~J/m^3~energy per volume;B~T~magnetic field;mu0~N/A^2~vacuum permeability~mu0|a field in vacuum|OpenStax University Physics Volume 2, section 14.3 Energy in a Magnetic Field
sc-drift|semiconductors|Drift speed of a carrier|vd=mu*Ef|vd~m/s~drift speed;mu~m^2/(V*s)~mobility;Ef~V/m~electric field|a field too weak to saturate the speed|Hu, Modern Semiconductor Devices for Integrated Circuits, section 2.2 Drift
sc-conductivity|semiconductors|Conductivity of a semiconductor|sig=q*(n*mun+p*mup)|sig~S/m~conductivity;q~C~elementary charge~e_c;n~1/m^3~electrons per volume;mun~m^2/(V*s)~mobility of the electrons;p~1/m^3~holes per volume;mup~m^2/(V*s)~mobility of the holes|a uniform semiconductor|Hu, Modern Semiconductor Devices for Integrated Circuits, section 2.2 Drift
sc-einstein|semiconductors|Diffusion constant from the mobility|D=mu*kB*T/q|D~m^2/s~diffusion constant;mu~m^2/(V*s)~mobility;kB~J/K~Boltzmann constant~k_B;T~K~absolute temperature;q~C~elementary charge~e_c|not too heavily doped|Hu, Modern Semiconductor Devices for Integrated Circuits, section 2.5 Einstein Relationship Between D and mu
sc-built-in|semiconductors|Built-in voltage of a junction|Vbi=kB*T*ln(Na*Nd/ni^2)/q|Vbi~V~built-in voltage;kB~J/K~Boltzmann constant~k_B;T~K~absolute temperature;Na~1/m^3~acceptors per volume on the p side;Nd~1/m^3~donors per volume on the n side;ni~1/m^3~intrinsic carriers per volume;q~C~elementary charge~e_c|an abrupt junction in equilibrium|Hu, Modern Semiconductor Devices for Integrated Circuits, section 4.1 Building Blocks of the PN Junction Theory
sc-depletion|semiconductors|Width of the depletion layer|Wd=sqrt(2*eps*(Vbi+Vr)*(1/Na+1/Nd)/q)|Wd~m~width of the depletion layer;eps~F/m~permittivity of the semiconductor;Vbi~V~built-in voltage;Vr~V~reverse voltage;Na~1/m^3~acceptors per volume on the p side;Nd~1/m^3~donors per volume on the n side;q~C~elementary charge~e_c|an abrupt junction|Hu, Modern Semiconductor Devices for Integrated Circuits, section 4.3 Reverse-biased PN Junction
sc-junction-capacitance|semiconductors|Capacitance of a junction|C=eps*A/Wd|C~F~capacitance;eps~F/m~permittivity of the semiconductor;A~m^2~area of the junction;Wd~m~width of the depletion layer|reverse bias or a small forward bias|Hu, Modern Semiconductor Devices for Integrated Circuits, section 4.4 Capacitance-Voltage Characteristics
sc-diode|semiconductors|Current of a diode|I=I0*(exp(q*V/(kB*T))-1)|I~A~current;I0~A~saturation current;q~C~elementary charge~e_c;V~V~forward voltage;kB~J/K~Boltzmann constant~k_B;T~K~absolute temperature|an ideal junction with no series resistance|Hu, Modern Semiconductor Devices for Integrated Circuits, section 4.9 PN Diode IV Characteristics
sc-solar-cell|semiconductors|Current of a solar cell|I=Isc-I0*(exp(q*V/(kB*T))-1)|I~A~current delivered;Isc~A~short-circuit current;I0~A~saturation current;q~C~elementary charge~e_c;V~V~voltage of the cell;kB~J/K~Boltzmann constant~k_B;T~K~absolute temperature|an ideal junction with no series resistance|Hu, Modern Semiconductor Devices for Integrated Circuits, section 4.12 Solar Cells
sc-solar-power|semiconductors|Greatest power of a solar cell|Pm=Isc*Voc*FF|Pm~W~greatest power;Isc~A~short-circuit current;Voc~V~open-circuit voltage;FF~1~fill factor, about 0.75|the best load is connected|Hu, Modern Semiconductor Devices for Integrated Circuits, section 4.12 Solar Cells
sc-led|semiconductors|Wavelength of a light-emitting diode|lambda=h*c/Eg|lambda~m~wavelength;h~J*s~Planck constant~h_P;c~m/s~speed of light in vacuum~c0;Eg~J~band gap|light from the recombination across the gap|Hu, Modern Semiconductor Devices for Integrated Circuits, section 4.13 Light-Emitting Diodes and Solid-State Lighting
sc-mos-linear|semiconductors|MOS transistor below saturation|Id=mun*Cox*W*((Vgs-Vt)*Vds-mb*Vds^2/2)/L|Id~A~drain current;mun~m^2/(V*s)~surface mobility;Cox~F/m^2~oxide capacitance per area;W~m~width of the channel;Vgs~V~gate voltage;Vt~V~threshold voltage;Vds~V~drain voltage;mb~1~body-effect factor, 1 to 1.4;L~m~length of the channel|a long channel and Vds up to (Vgs-Vt)/mb|Hu, Modern Semiconductor Devices for Integrated Circuits, section 6.6 Basic MOSFET IV Model
sc-mos-saturation|semiconductors|MOS transistor in saturation|Id=mun*Cox*W*(Vgs-Vt)^2/(2*mb*L)|Id~A~drain current;mun~m^2/(V*s)~surface mobility;Cox~F/m^2~oxide capacitance per area;W~m~width of the channel;Vgs~V~gate voltage;Vt~V~threshold voltage;mb~1~body-effect factor, 1 to 1.4;L~m~length of the channel|a long channel and Vds above (Vgs-Vt)/mb|Hu, Modern Semiconductor Devices for Integrated Circuits, section 6.6 Basic MOSFET IV Model
sc-mos-transconductance|semiconductors|Transconductance of a MOS transistor|gm=mun*Cox*W*(Vgs-Vt)/(mb*L)|gm~S~transconductance;mun~m^2/(V*s)~surface mobility;Cox~F/m^2~oxide capacitance per area;W~m~width of the channel;Vgs~V~gate voltage;Vt~V~threshold voltage;mb~1~body-effect factor, 1 to 1.4;L~m~length of the channel|a long channel in saturation|Hu, Modern Semiconductor Devices for Integrated Circuits, section 6.6 Basic MOSFET IV Model
sc-switching-power|semiconductors|Power of a switching circuit|P=act*C*Vdd^2*f|P~W~dynamic power;act~1~part of the clock cycles in which it switches;C~F~capacitance;Vdd~V~supply voltage;f~Hz~clock frequency|a CMOS circuit, leakage left out|Hu, Modern Semiconductor Devices for Integrated Circuits, section 6.7 CMOS Inverter, a Circuit Example
sc-thermal-noise|semiconductors|Thermal noise of a resistor|vn=sqrt(4*kB*T*R*df)|vn~V~root mean square noise voltage;kB~J/K~Boltzmann constant~k_B;T~K~absolute temperature;R~ohm~resistance;df~Hz~bandwidth|a resistor in equilibrium|Hu, Modern Semiconductor Devices for Integrated Circuits, section 6.15 MOSFET Noises
sc-transistor|semiconductors|Collector current of a bipolar transistor|Icl=Is*exp(q*Vbe/(kB*T))|Icl~A~collector current;Is~A~saturation current;q~C~elementary charge~e_c;Vbe~V~base-emitter voltage;kB~J/K~Boltzmann constant~k_B;T~K~absolute temperature|the active region and moderate currents|Hu, Modern Semiconductor Devices for Integrated Circuits, section 8.2 Collector Current
sc-current-gain|semiconductors|Current gain of a bipolar transistor|bf=Icl/Ib|bf~1~current gain;Icl~A~collector current;Ib~A~base current|the active region|Hu, Modern Semiconductor Devices for Integrated Circuits, section 8.4 Current Gain
op-index|optics|Refractive index|n=c/v|n~1~refractive index;c~m/s~speed of light in vacuum~c0;v~m/s~speed of light in the medium|a transparent medium|OpenStax University Physics Volume 3, section 1.1 The Propagation of Light
op-snell|optics|Snell law|n1*sin(theta1)=n2*sin(theta2)|n1~1~index of the first medium;theta1~rad~angle of incidence~acute;n2~1~index of the second medium;theta2~rad~angle of refraction~acute|angles from the normal, at a flat boundary|OpenStax University Physics Volume 3, section 1.3 Refraction
op-critical|optics|Critical angle|sin(thetac)=n2/n1|thetac~rad~critical angle~acute;n1~1~index of the medium the light is in;n2~1~index of the other medium|n2 is less than n1|OpenStax University Physics Volume 3, section 1.4 Total Internal Reflection
op-brewster|optics|Brewster angle|tan(thetab)=n2/n1|thetab~rad~angle of incidence for polarised reflection~acute;n1~1~index of the first medium;n2~1~index of the second medium|reflection at a flat boundary between two transparent media|OpenStax University Physics Volume 3, section 1.7 Polarization
op-malus|optics|Malus law|Ip=I0*cos(theta)^2|Ip~W/m^2~intensity passed;I0~W/m^2~intensity of the polarised light;theta~rad~angle between the polarisation and the filter axis~acute|an ideal polarising filter|OpenStax University Physics Volume 3, section 1.7 Polarization
op-lens|optics|Thin lens equation|1/f=1/do+1/di|f~m~focal length;do~m~object distance;di~m~image distance|a thin lens and rays near the axis|OpenStax University Physics Volume 3, section 2.4 Thin Lenses
op-magnification|optics|Magnification|mag=-di/do|mag~1~linear magnification, negative for an inverted image;di~m~image distance;do~m~object distance|a thin lens or a mirror and rays near the axis|OpenStax University Physics Volume 3, section 2.4 Thin Lenses
op-lensmaker|optics|Lens maker equation|1/f=(n-1)*(1/R1-1/R2)|f~m~focal length;n~1~index of the lens relative to its surroundings;R1~m~radius of the first surface;R2~m~radius of the second surface|a thin lens, radii with the usual sign convention|OpenStax University Physics Volume 3, section 2.4 Thin Lenses
op-double-slit|optics|Bright fringes of two slits|d*sin(theta)=m*lambda|d~m~distance between the slits;theta~rad~angle of the fringe~acute;m~1~order of the fringe;lambda~m~wavelength|coherent light of one wavelength|OpenStax University Physics Volume 3, section 3.1 Young's Double-Slit Interference
op-rayleigh|optics|Rayleigh limit of resolution|theta=1.22*lambda/D|theta~rad~smallest angle resolved;lambda~m~wavelength;D~m~diameter of the aperture|a circular aperture and a small angle|OpenStax University Physics Volume 3, section 4.5 Circular Apertures and Resolution
op-mirror-focus|optics|Focal length of a mirror|f=R/2|f~m~focal length, positive for a concave mirror;R~m~radius of the mirror|rays near the axis|OpenStax University Physics Volume 3, section 2.2 Spherical Mirrors
op-surface|optics|Image by a curved surface|n1/do+n2/di=(n2-n1)/R|n1~1~index of the first medium;do~m~object distance;n2~1~index of the second medium;di~m~image distance;R~m~radius, positive when it bulges toward the object|rays near the axis|OpenStax University Physics Volume 3, section 2.3 Images Formed by Refraction
op-power|optics|Power of a lens|P=1/f|P~1/m~power in dioptres;f~m~focal length|a thin lens|OpenStax University Physics Volume 3, section 2.5 The Eye
op-lenses|optics|Two thin lenses in contact|1/f=1/f1+1/f2|f~m~focal length of the pair;f1~m~first focal length;f2~m~second focal length|thin lenses that touch|OpenStax University Physics Volume 3, section 2.5 The Eye
op-magnifier|optics|Magnifying glass|mag=1+nr/f|mag~1~angular magnification;nr~m~nearest distance of clear sight, 0.25 m as a rule;f~m~focal length|the image at the nearest distance of clear sight|OpenStax University Physics Volume 3, section 2.7 The Simple Magnifier
op-microscope|optics|Magnification of a microscope|mag=-L*nr/(fob*fey)|mag~1~magnification, negative for an inverted image;L~m~tube length between the focal points;nr~m~nearest distance of clear sight, 0.25 m as a rule;fob~m~focal length of the objective;fey~m~focal length of the eyepiece|the final image far away|OpenStax University Physics Volume 3, section 2.8 Microscopes and Telescopes
op-telescope|optics|Magnification of a telescope|mag=-fob/fey|mag~1~angular magnification, negative for an inverted image;fob~m~focal length of the objective;fey~m~focal length of the eyepiece|a distant object and a final image far away|OpenStax University Physics Volume 3, section 2.8 Microscopes and Telescopes
op-fringe-spacing|optics|Distance between bright fringes|dy=lambda*L/d|dy~m~distance between neighbouring fringes;lambda~m~wavelength;L~m~distance to the screen;d~m~distance between the slits|small angles|OpenStax University Physics Volume 3, section 3.1 Young's Double-Slit Interference
op-thin-film|optics|Bright reflection from a thin film|2*nf*th=(m+1/2)*lambda|nf~1~index of the film;th~m~thickness of the film;m~1~order: 0, 1, 2 and so on;lambda~m~wavelength in vacuum|light straight on, and a half-wave shift at one surface only|OpenStax University Physics Volume 3, section 3.4 Interference in Thin Films
op-michelson|optics|Mirror movement of an interferometer|dd=m*lambda/2|dd~m~distance the mirror moved;m~1~number of fringes that passed;lambda~m~wavelength|a Michelson interferometer|OpenStax University Physics Volume 3, section 3.5 The Michelson Interferometer
op-single-slit|optics|Dark fringes of one slit|D*sin(theta)=m*lambda|D~m~width of the slit;theta~rad~angle of the fringe~acute;m~1~order: 1, 2, 3 and so on;lambda~m~wavelength|light of one wavelength and a distant screen|OpenStax University Physics Volume 3, section 4.1 Single-Slit Diffraction
op-grating|optics|Bright lines of a grating|d*sin(theta)=m*lambda|d~m~distance between the lines;theta~rad~angle of the line~acute;m~1~order;lambda~m~wavelength|light of one wavelength falling straight on|OpenStax University Physics Volume 3, section 4.4 Diffraction Gratings
op-bragg|optics|Bragg law|m*lambda=2*d*sin(theta)|m~1~order;lambda~m~wavelength;d~m~distance between the planes;theta~rad~angle between the ray and the planes~acute|x-rays reflected by a crystal|OpenStax University Physics Volume 3, section 4.6 X-Ray Diffraction
wv-speed|waves|Wave speed|v=f*lambda|v~m/s~wave speed;f~Hz~frequency;lambda~m~wavelength|a periodic wave|OpenStax University Physics Volume 1, section 16.1 Traveling Waves
wv-angular|waves|Angular frequency|omega=2*pi*f|omega~rad/s~angular frequency;f~Hz~frequency|a periodic motion|OpenStax University Physics Volume 1, section 15.1 Simple Harmonic Motion
wv-pendulum|waves|Simple pendulum|Tp=2*pi*sqrt(L/g)|Tp~s~period;L~m~length of the pendulum;g~m/s^2~acceleration of free fall~g_n|small swings of a point mass on a light string|OpenStax University Physics Volume 1, section 15.4 Pendulums
wv-mass-spring|waves|Mass on a spring|Tp=2*pi*sqrt(m/k)|Tp~s~period;m~kg~mass;k~N/m~spring constant|no damping and a light spring|OpenStax University Physics Volume 1, section 15.1 Simple Harmonic Motion
wv-string|waves|Speed on a stretched string|v=sqrt(Ft/mu)|v~m/s~wave speed;Ft~N~tension;mu~kg/m~mass per length|small transverse waves on a flexible string|OpenStax University Physics Volume 1, section 16.3 Wave Speed on a Stretched String
wv-sound|waves|Speed of sound in an ideal gas|v=sqrt(gamma*R*T/M)|v~m/s~speed of sound;gamma~1~ratio of the heat capacities;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature;M~kg/mol~molar mass|an ideal gas|OpenStax University Physics Volume 1, section 17.2 Speed of Sound
wv-level|waves|Sound intensity level|beta=10*log10(Is/I0)|beta~1~level in decibels;Is~W/m^2~intensity;I0~W/m^2~reference intensity|the usual reference in air is 1e-12 W per square metre|OpenStax University Physics Volume 1, section 17.3 Sound Intensity
wv-doppler|waves|Doppler shift of sound|fo=fs*(v+vo)/(v-vs)|fo~Hz~frequency heard;fs~Hz~frequency of the source;v~m/s~speed of sound;vo~m/s~speed of the observer toward the source;vs~m/s~speed of the source toward the observer|motion along the line joining them, slower than sound|OpenStax University Physics Volume 1, section 17.7 The Doppler Effect
wv-photon|waves|Energy of a photon|E=h*f|E~J~energy;h~J*s~Planck constant~h_P;f~Hz~frequency|light of one frequency|OpenStax University Physics Volume 3, section 6.2 Photoelectric Effect
wv-debroglie|waves|De Broglie wavelength|lambda=h/p|lambda~m~wavelength;h~J*s~Planck constant~h_P;p~kg*m/s~momentum|a particle of momentum p|OpenStax University Physics Volume 3, section 6.5 De Broglie's Matter Waves
wv-shm-speed|waves|Speed in simple harmonic motion|v=omega*sqrt(A^2-x^2)|v~m/s~speed at the position x;omega~rad/s~angular frequency;A~m~amplitude;x~m~distance from the middle|no damping|OpenStax University Physics Volume 1, section 15.2 Energy in Simple Harmonic Motion
wv-shm-greatest|waves|Greatest acceleration in simple harmonic motion|am=A*omega^2|am~m/s^2~greatest acceleration;A~m~amplitude;omega~rad/s~angular frequency|no damping|OpenStax University Physics Volume 1, section 15.1 Simple Harmonic Motion
wv-shm-energy|waves|Energy of simple harmonic motion|E=k*A^2/2|E~J~total energy;k~N/m~spring constant;A~m~amplitude|no damping|OpenStax University Physics Volume 1, section 15.2 Energy in Simple Harmonic Motion
wv-physical-pendulum|waves|Physical pendulum|Tp=2*pi*sqrt(Ip/(m*g*L))|Tp~s~period;Ip~kg*m^2~moment of inertia about the pivot;m~kg~mass;g~m/s^2~acceleration of free fall~g_n;L~m~distance from the pivot to the centre of mass|small swings of a rigid body|OpenStax University Physics Volume 1, section 15.4 Pendulums
wv-torsion-pendulum|waves|Torsional pendulum|Tp=2*pi*sqrt(Ic/kap)|Tp~s~period;Ic~kg*m^2~moment of inertia about the wire;kap~N*m/rad~torsion constant of the wire|twist within the elastic limit|OpenStax University Physics Volume 1, section 15.4 Pendulums
wv-damped|waves|Angular frequency of a damped oscillation|omegad=sqrt(k/m-(b/(2*m))^2)|omegad~rad/s~angular frequency;k~N/m~spring constant;m~kg~mass;b~kg/s~damping constant|damping proportional to the speed and light enough to oscillate|OpenStax University Physics Volume 1, section 15.5 Damped Oscillations
wv-damped-amplitude|waves|Amplitude of a damped oscillation|A=A0*exp(-b*t/(2*m))|A~m~amplitude after the time t;A0~m~amplitude at the start;b~kg/s~damping constant;t~s~time;m~kg~mass|damping proportional to the speed and light enough to oscillate|OpenStax University Physics Volume 1, section 15.5 Damped Oscillations
wv-number|waves|Wave number|k=2*pi/lambda|k~rad/m~wave number;lambda~m~wavelength|a periodic wave|OpenStax University Physics Volume 1, section 16.2 Mathematics of Waves
wv-string-power|waves|Power carried by a wave on a string|P=mu*A^2*omega^2*v/2|P~W~average power;mu~kg/m~mass per length;A~m~amplitude;omega~rad/s~angular frequency;v~m/s~wave speed|a sinusoidal wave|OpenStax University Physics Volume 1, section 16.4 Energy and Power of a Wave
wv-string-harmonics|waves|Harmonics of a string or an open pipe|fn=n*v/(2*L)|fn~Hz~frequency of the harmonic;n~1~number of the harmonic: 1, 2, 3 and so on;v~m/s~wave speed;L~m~length|both ends of the string fixed, or both ends of the pipe open|OpenStax University Physics Volume 1, section 16.6 Standing Waves and Resonance
wv-closed-pipe|waves|Harmonics of a pipe closed at one end|fn=n*v/(4*L)|fn~Hz~frequency of the harmonic;n~1~number of the harmonic: 1, 3, 5 and so on;v~m/s~speed of sound;L~m~length|a narrow pipe|OpenStax University Physics Volume 1, section 17.4 Normal Modes of a Standing Sound Wave
wv-beats|waves|Beat frequency|fb=f1-f2|fb~Hz~beats per second;f1~Hz~higher frequency;f2~Hz~lower frequency|two tones close in frequency|OpenStax University Physics Volume 1, section 17.6 Beats
wv-sound-fluid|waves|Speed of sound in a fluid|v=sqrt(B/rho)|v~m/s~speed of sound;B~Pa~bulk modulus;rho~kg/m^3~density|small sound waves|OpenStax University Physics Volume 1, section 17.2 Speed of Sound
wv-sound-rod|waves|Speed of sound in a solid rod|v=sqrt(Ey/rho)|v~m/s~speed of sound along the rod;Ey~Pa~modulus of elasticity;rho~kg/m^3~density|a rod that is thin beside the wavelength|OpenStax University Physics Volume 1, section 17.2 Speed of Sound
wv-spread|waves|Intensity of a point source|Is=P/(4*pi*r^2)|Is~W/m^2~intensity;P~W~power of the source;r~m~distance|equal in all directions and nothing absorbed|OpenStax University Physics Volume 1, section 17.3 Sound Intensity
wv-sound-pressure|waves|Intensity from the sound pressure|Is=dpm^2/(2*rho*v)|Is~W/m^2~intensity;dpm~Pa~pressure amplitude;rho~kg/m^3~density of the medium;v~m/s~speed of sound|a sinusoidal wave|OpenStax University Physics Volume 1, section 17.3 Sound Intensity
mp-time-dilation|modern-physics|Time dilation|dt=tau/sqrt(1-v^2/c^2)|dt~s~time seen from outside;tau~s~time on the moving clock;v~m/s~speed of the clock;c~m/s~speed of light in vacuum~c0|constant velocity|OpenStax University Physics Volume 3, section 5.3 Time Dilation
mp-length-contraction|modern-physics|Length contraction|L=L0*sqrt(1-v^2/c^2)|L~m~length seen from outside;L0~m~length at rest;v~m/s~speed;c~m/s~speed of light in vacuum~c0|a length along the motion|OpenStax University Physics Volume 3, section 5.4 Length Contraction
mp-velocity-addition|modern-physics|Addition of velocities near the speed of light|u=(up+v)/(1+up*v/c^2)|u~m/s~velocity seen from outside;up~m/s~velocity in the moving frame;v~m/s~velocity of the frame;c~m/s~speed of light in vacuum~c0|all velocities along one line|OpenStax University Physics Volume 3, section 5.6 Relativistic Velocity Transformation
mp-light-doppler|modern-physics|Doppler shift of light|fo=fs*sqrt((1-v/c)/(1+v/c))|fo~Hz~frequency seen;fs~Hz~frequency of the source;v~m/s~speed of the source away from the observer;c~m/s~speed of light in vacuum~c0|motion along the line joining them|OpenStax University Physics Volume 3, section 5.7 Doppler Effect for Light
mp-momentum|modern-physics|Relativistic momentum|p=m*v/sqrt(1-v^2/c^2)|p~kg*m/s~momentum;m~kg~rest mass;v~m/s~speed;c~m/s~speed of light in vacuum~c0|any speed below that of light|OpenStax University Physics Volume 3, section 5.8 Relativistic Momentum
mp-energy|modern-physics|Relativistic energy|E=m*c^2/sqrt(1-v^2/c^2)|E~J~total energy;m~kg~rest mass;c~m/s~speed of light in vacuum~c0;v~m/s~speed|any speed below that of light|OpenStax University Physics Volume 3, section 5.9 Relativistic Energy
mp-kinetic|modern-physics|Relativistic kinetic energy|K=m*c^2*(1/sqrt(1-v^2/c^2)-1)|K~J~kinetic energy;m~kg~rest mass;c~m/s~speed of light in vacuum~c0;v~m/s~speed|any speed below that of light|OpenStax University Physics Volume 3, section 5.9 Relativistic Energy
mp-energy-parts|modern-physics|Kinetic and rest energy|E=K+m*c^2|E~J~total energy;K~J~kinetic energy;m~kg~rest mass;c~m/s~speed of light in vacuum~c0|a free particle|OpenStax University Physics Volume 3, section 5.9 Relativistic Energy
mp-energy-momentum|modern-physics|Energy from the momentum|E^2=(p*c)^2+(m*c^2)^2|E~J~total energy;p~kg*m/s~momentum;c~m/s~speed of light in vacuum~c0;m~kg~rest mass|a free particle|OpenStax University Physics Volume 3, section 5.9 Relativistic Energy
mp-black-hole|modern-physics|Schwarzschild radius|Rs=2*G*M/c^2|Rs~m~radius of the event horizon;G~m^3/(kg*s^2)~gravitational constant~G_N;M~kg~mass;c~m/s~speed of light in vacuum~c0|a body that does not turn|OpenStax University Physics Volume 1, section 13.7 Einstein's Theory of Gravity
mp-photoelectric|modern-physics|Photoelectric effect|K=h*f-phi|K~J~greatest kinetic energy of an electron;h~J*s~Planck constant~h_P;f~Hz~frequency of the light;phi~J~work function|the frequency is above the cut-off|OpenStax University Physics Volume 3, section 6.2 Photoelectric Effect
mp-photon-wavelength|modern-physics|Energy of a photon from its wavelength|E=h*c/lambda|E~J~energy;h~J*s~Planck constant~h_P;c~m/s~speed of light in vacuum~c0;lambda~m~wavelength in vacuum|light of one wavelength|OpenStax University Physics Volume 3, section 6.2 Photoelectric Effect
mp-photon-momentum|modern-physics|Momentum of a photon|p=h/lambda|p~kg*m/s~momentum;h~J*s~Planck constant~h_P;lambda~m~wavelength|light of one wavelength|OpenStax University Physics Volume 3, section 6.3 The Compton Effect
mp-compton|modern-physics|Compton shift|dl=h*(1-cos(theta))/(m*c)|dl~m~gain of wavelength;h~J*s~Planck constant~h_P;theta~rad~angle of scattering;m~kg~mass of the particle hit~m_e;c~m/s~speed of light in vacuum~c0|a particle at rest that is hit by a photon|OpenStax University Physics Volume 3, section 6.3 The Compton Effect
mp-rydberg|modern-physics|Rydberg formula|1/lambda=Rinf*(1/n1^2-1/n2^2)|lambda~m~wavelength;Rinf~1/m~Rydberg constant~R_inf;n1~1~number of the lower level;n2~1~number of the upper level|hydrogen, with a nucleus of unlimited mass|OpenStax University Physics Volume 3, section 6.4 Bohr's Model of the Hydrogen Atom
mp-bohr-energy|modern-physics|Energy levels of hydrogen|En=-h*c*Rinf*Z^2/n^2|En~J~energy of the level;h~J*s~Planck constant~h_P;c~m/s~speed of light in vacuum~c0;Rinf~1/m~Rydberg constant~R_inf;Z~1~charge number of the nucleus;n~1~number of the level|one electron about a heavy nucleus|OpenStax University Physics Volume 3, section 6.4 Bohr's Model of the Hydrogen Atom
mp-bohr-radius|modern-physics|Radius of a Bohr orbit|r=a0*n^2/Z|r~m~radius;a0~m~Bohr radius~a_0;n~1~number of the level;Z~1~charge number of the nucleus|one electron about a heavy nucleus|OpenStax University Physics Volume 3, section 6.4 Bohr's Model of the Hydrogen Atom
mp-electron-wavelength|modern-physics|Wavelength of accelerated electrons|lambda=h/sqrt(2*m*q*V)|lambda~m~wavelength;h~J*s~Planck constant~h_P;m~kg~mass~m_e;q~C~charge~e_c;V~V~accelerating voltage|speeds far below that of light|OpenStax University Physics Volume 3, section 6.5 De Broglie's Matter Waves
mp-uncertainty|modern-physics|Uncertainty of position and momentum|dx*dp=h/(4*pi)|dx~m~uncertainty of the position;dp~kg*m/s~least uncertainty of the momentum;h~J*s~Planck constant~h_P|the least product of the two|OpenStax University Physics Volume 3, section 7.2 The Heisenberg Uncertainty Principle
mp-box|modern-physics|Energy of a particle in a box|E=n^2*h^2/(8*m*L^2)|E~J~energy of the state;n~1~number of the state;h~J*s~Planck constant~h_P;m~kg~mass~m_e;L~m~width of the box|walls that cannot be passed, one dimension|OpenStax University Physics Volume 3, section 7.4 The Quantum Particle in a Box
mp-oscillator|modern-physics|Energy of a quantum oscillator|E=(n+1/2)*h*f|E~J~energy of the state;n~1~number of the state: 0, 1, 2 and so on;h~J*s~Planck constant~h_P;f~Hz~frequency|a harmonic oscillator|OpenStax University Physics Volume 3, section 7.5 The Quantum Harmonic Oscillator
mp-tunnelling|modern-physics|Tunnelling through a barrier|Tr=16*(E/U0)*(1-E/U0)*exp(-2*bet*L)|Tr~1~chance of passing;E~J~energy of the particle;U0~J~height of the barrier;bet~1/m~decay constant in the barrier;L~m~width of the barrier|a wide barrier that is higher than E|OpenStax University Physics Volume 3, section 7.6 The Quantum Tunneling of Particles through Potential Barriers
nu-decay|nuclear|Radioactive decay|N=N0*exp(-lam*t)|N~1~nuclei left;N0~1~nuclei at the start;lam~1/s~decay constant;t~s~time|a large number of nuclei|OpenStax University Physics Volume 3, section 10.3 Radioactive Decay
nu-half-lives|nuclear|Radioactive decay from the half-life|N=N0*2^(-t/Th)|N~1~nuclei left;N0~1~nuclei at the start;t~s~time;Th~s~half-life|a large number of nuclei|OpenStax University Physics Volume 3, section 10.3 Radioactive Decay
nu-half-life|nuclear|Half-life|Th=ln(2)/lam|Th~s~half-life;lam~1/s~decay constant|exponential decay|OpenStax University Physics Volume 3, section 10.3 Radioactive Decay
nu-activity|nuclear|Activity|Ac=lam*N|Ac~Bq~decays per second;lam~1/s~decay constant;N~1~number of nuclei|a large number of nuclei|OpenStax University Physics Volume 3, section 10.3 Radioactive Decay
nu-binding|nuclear|Binding energy of a nucleus|Eb=(Z*mp+Nn*mn-M)*c^2|Eb~J~binding energy;Z~1~number of protons;mp~kg~mass of the proton~m_p;Nn~1~number of neutrons;mn~kg~mass of the neutron~m_n;M~kg~mass of the bare nucleus;c~m/s~speed of light in vacuum~c0|the mass of the nucleus without its electrons|OpenStax University Physics Volume 3, section 10.2 Nuclear Binding Energy
nu-reaction|nuclear|Energy released by a reaction|Q=(mi-mf)*c^2|Q~J~energy released, negative when it is taken up;mi~kg~total mass before;mf~kg~total mass after;c~m/s~speed of light in vacuum~c0|rest masses of all the particles|OpenStax University Physics Volume 3, section 10.4 Nuclear Reactions
nu-dose|nuclear|Absorbed dose|D=E/m|D~Gy~absorbed dose;E~J~energy taken up;m~kg~mass of the tissue|the energy is spread evenly|OpenStax University Physics Volume 3, section 10.7 Medical Applications and Biological Effects of Nuclear Radiation
nu-equivalent-dose|nuclear|Equivalent dose|H=D*Wr|H~Sv~equivalent dose;D~Gy~absorbed dose;Wr~1~relative biological effectiveness of the radiation|one kind of radiation|OpenStax University Physics Volume 3, section 10.7 Medical Applications and Biological Effects of Nuclear Radiation
ch-moles|chemistry|Amount of a substance|n=m/M|n~mol~amount;m~kg~mass;M~kg/mol~molar mass|a pure substance|OpenStax Chemistry 2e, section 3.1 Formula Mass and the Mole Concept
ch-molarity|chemistry|Molar concentration|c=n/V|c~mol/m^3~concentration;n~mol~amount of the solute;V~m^3~volume of the solution|a uniform solution|OpenStax Chemistry 2e, section 3.3 Molarity
ch-dilution|chemistry|Dilution|c1*V1=c2*V2|c1~mol/m^3~concentration before;V1~m^3~volume before;c2~mol/m^3~concentration after;V2~m^3~volume after|only solvent is added|OpenStax Chemistry 2e, section 3.3 Molarity
ch-yield|chemistry|Percent yield|yld=100*ma/mt|yld~1~yield in percent;ma~kg~mass obtained;mt~kg~greatest mass possible|the limiting reactant is used up|OpenStax Chemistry 2e, section 4.4 Reaction Yields
ch-partial-pressure|chemistry|Partial pressure|pa=xa*p|pa~Pa~partial pressure of the gas;xa~1~mole fraction of the gas;p~Pa~total pressure|a mixture of ideal gases|OpenStax Chemistry 2e, section 9.3 Stoichiometry of Gaseous Substances, Mixtures, and Reactions
ch-vapour-pressure|chemistry|Vapour pressure at another temperature|ln(p2/p1)=dH*(1/T1-1/T2)/R|p2~Pa~vapour pressure at T2;p1~Pa~vapour pressure at T1;dH~J/mol~molar heat of vaporisation;T1~K~first absolute temperature;T2~K~second absolute temperature;R~J/(mol*K)~molar gas constant~R_gas|the heat of vaporisation is constant|OpenStax Chemistry 2e, section 10.3 Phase Transitions
ch-henry|chemistry|Gas dissolved in a liquid|c=kh*p|c~mol/m^3~concentration of the dissolved gas;kh~mol/(m^3*Pa)~Henry constant;p~Pa~partial pressure of the gas|a dilute solution at one temperature|OpenStax Chemistry 2e, section 11.3 Solubility
ch-raoult|chemistry|Vapour pressure of a solution|ps=xs*p0|ps~Pa~vapour pressure of the solution;xs~1~mole fraction of the solvent;p0~Pa~vapour pressure of the pure solvent|a solute that does not evaporate, ideal solution|OpenStax Chemistry 2e, section 11.4 Colligative Properties
ch-boiling|chemistry|Boiling point of a solution|dT=Kb*mb|dT~K~change of the boiling temperature;Kb~K*kg/mol~boiling point constant, 0.512 K kg/mol for water;mb~mol/kg~molality of the dissolved particles|a dilute solution|OpenStax Chemistry 2e, section 11.4 Colligative Properties
ch-freezing|chemistry|Freezing point of a solution|dT=Kf*mb|dT~K~change of the freezing temperature, downward;Kf~K*kg/mol~freezing point constant, 1.86 K kg/mol for water;mb~mol/kg~molality of the dissolved particles|a dilute solution|OpenStax Chemistry 2e, section 11.4 Colligative Properties
ch-osmosis|chemistry|Osmotic pressure|po=c*R*T|po~Pa~osmotic pressure;c~mol/m^3~concentration of the dissolved particles;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature|a dilute solution|OpenStax Chemistry 2e, section 11.4 Colligative Properties
ch-first-order|chemistry|First-order reaction|c=cs*exp(-k*t)|c~mol/m^3~concentration after the time t;cs~mol/m^3~concentration at the start;k~1/s~rate constant;t~s~time|one temperature|OpenStax Chemistry 2e, section 12.4 Integrated Rate Laws
ch-second-order|chemistry|Second-order reaction|1/c=1/cs+k*t|c~mol/m^3~concentration after the time t;cs~mol/m^3~concentration at the start;k~m^3/(mol*s)~rate constant;t~s~time|one temperature and one reactant|OpenStax Chemistry 2e, section 12.4 Integrated Rate Laws
ch-arrhenius|chemistry|Arrhenius equation|k=Af*exp(-Ea/(R*T))|k~1/s~rate constant;Af~1/s~frequency factor;Ea~J/mol~activation energy;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature|a first-order reaction, or units of k and Af changed alike|OpenStax Chemistry 2e, section 12.5 Collision Theory
ch-arrhenius-two|chemistry|Rate constants at two temperatures|ln(k2/k1)=Ea*(1/T1-1/T2)/R|k2~1/s~rate constant at T2;k1~1/s~rate constant at T1;Ea~J/mol~activation energy;T1~K~first absolute temperature;T2~K~second absolute temperature;R~J/(mol*K)~molar gas constant~R_gas|the activation energy is constant|OpenStax Chemistry 2e, section 12.5 Collision Theory
ch-ph|chemistry|pH of a solution|pH=-log10(aH)|pH~1~pH;aH~1~concentration of hydronium ions in mol/L, as a plain number|a dilute solution|OpenStax Chemistry 2e, section 14.2 pH and pOH
ch-poh|chemistry|pH and pOH|pH+pOH=14|pH~1~pH;pOH~1~pOH|water at 25 degrees Celsius|OpenStax Chemistry 2e, section 14.2 pH and pOH
ch-buffer|chemistry|pH of a buffer|pH=pKa+log10(cb/ca)|pH~1~pH;pKa~1~pKa of the acid;cb~mol/m^3~concentration of the base form;ca~mol/m^3~concentration of the acid form|both forms are present in quantity|OpenStax Chemistry 2e, section 14.6 Buffers
ch-gibbs|chemistry|Gibbs free energy|dG=dH-T*dS|dG~J/mol~change of free energy;dH~J/mol~change of enthalpy;T~K~absolute temperature;dS~J/(mol*K)~change of entropy|constant temperature and pressure|OpenStax Chemistry 2e, section 16.4 Free Energy
ch-equilibrium|chemistry|Free energy and equilibrium|dG=-R*T*ln(Kq)|dG~J/mol~standard change of free energy;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature;Kq~1~equilibrium constant|a reaction at equilibrium|OpenStax Chemistry 2e, section 16.4 Free Energy
ch-cell-energy|chemistry|Free energy of a cell|dG=-n*F*E|dG~J/mol~change of free energy;n~1~electrons moved per formula;F~C/mol~Faraday constant~F_C;E~V~cell voltage|a cell that delivers no current|OpenStax Chemistry 2e, section 17.4 Potential, Free Energy, and Equilibrium
ch-nernst|chemistry|Nernst equation|E=E0-R*T*ln(Qr)/(n*F)|E~V~cell voltage;E0~V~standard cell voltage;R~J/(mol*K)~molar gas constant~R_gas;T~K~absolute temperature;Qr~1~reaction quotient;n~1~electrons moved per formula;F~C/mol~Faraday constant~F_C|a cell that delivers no current|OpenStax Chemistry 2e, section 17.4 Potential, Free Energy, and Equilibrium
ch-electrolysis|chemistry|Mass deposited by a current|m=M*I*t/(n*F)|m~kg~mass deposited;M~kg/mol~molar mass;I~A~current;t~s~time;n~1~electrons per ion;F~C/mol~Faraday constant~F_C|all the current goes into this reaction|OpenStax Chemistry 2e, section 17.7 Electrolysis
geo-circle-area|geometry|Area of a circle|A=pi*r^2|A~m^2~area;r~m~radius|a flat circle|OpenStax Prealgebra 2e, section 9.5 Solve Geometry Applications: Circles and Irregular Figures
geo-circumference|geometry|Circumference of a circle|Cc=2*pi*r|Cc~m~circumference;r~m~radius|a flat circle|OpenStax Prealgebra 2e, section 9.5 Solve Geometry Applications: Circles and Irregular Figures
geo-sphere-volume|geometry|Volume of a sphere|V=4*pi*r^3/3|V~m^3~volume;r~m~radius|a sphere|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
geo-sphere-area|geometry|Surface of a sphere|A=4*pi*r^2|A~m^2~surface area;r~m~radius|a sphere|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
geo-cylinder|geometry|Volume of a cylinder|V=pi*r^2*h|V~m^3~volume;r~m~radius of the base;h~m~height|a right circular cylinder|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
geo-cone|geometry|Volume of a cone|V=pi*r^2*h/3|V~m^3~volume;r~m~radius of the base;h~m~height|a circular cone|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
geo-triangle|geometry|Area of a triangle|A=b*h/2|A~m^2~area;b~m~base;h~m~height on that base|a flat triangle|OpenStax Prealgebra 2e, section 9.4 Use Properties of Rectangles, Triangles, and Trapezoids
geo-pythagoras|geometry|Pythagorean theorem|c^2=a^2+b^2|c~m~hypotenuse;a~m~one leg;b~m~other leg|a right triangle|OpenStax Prealgebra 2e, section 9.3 Use Properties of Angles, Triangles, and the Pythagorean Theorem
geo-cosines|geometry|Law of cosines|c^2=a^2+b^2-2*a*b*cos(gamma)|c~m~side opposite gamma;a~m~second side;b~m~third side;gamma~rad~angle between a and b|a flat triangle|OpenStax Algebra and Trigonometry 2e, section 10.2 Non-right Triangles: Law of Cosines
geo-sines|geometry|Law of sines|a/sin(alpha)=b/sin(beta)|a~m~side opposite alpha;alpha~rad~angle opposite a;b~m~side opposite beta;beta~rad~angle opposite b|a flat triangle|OpenStax Algebra and Trigonometry 2e, section 10.1 Non-right Triangles: Law of Sines
geo-rectangle|geometry|Area of a rectangle|A=a*b|A~m^2~area;a~m~length;b~m~width|a flat rectangle|OpenStax Prealgebra 2e, section 9.4 Use Properties of Rectangles, Triangles, and Trapezoids
geo-rectangle-perimeter|geometry|Perimeter of a rectangle|P=2*(a+b)|P~m~perimeter;a~m~length;b~m~width|a flat rectangle|OpenStax Prealgebra 2e, section 9.4 Use Properties of Rectangles, Triangles, and Trapezoids
geo-trapezoid|geometry|Area of a trapezoid|A=(a+b)*h/2|A~m^2~area;a~m~first parallel side;b~m~second parallel side;h~m~height|two sides are parallel|OpenStax Prealgebra 2e, section 9.4 Use Properties of Rectangles, Triangles, and Trapezoids
geo-parallelogram|geometry|Area of a parallelogram|A=a*b*sin(gamma)|A~m^2~area;a~m~one side;b~m~the side next to it;gamma~rad~angle between them|a flat parallelogram|Wolfram MathWorld, Parallelogram
geo-triangle-sides|geometry|Area of a triangle from two sides|A=a*b*sin(gamma)/2|A~m^2~area;a~m~one side;b~m~another side;gamma~rad~angle between them|a flat triangle|OpenStax Algebra and Trigonometry 2e, section 10.1 Non-right Triangles: Law of Sines
geo-half-perimeter|geometry|Half the perimeter of a triangle|s=(a+b+c)/2|s~m~half the perimeter;a~m~first side;b~m~second side;c~m~third side|a flat triangle|OpenStax Algebra and Trigonometry 2e, section 10.2 Non-right Triangles: Law of Cosines
geo-heron|geometry|Area of a triangle from its sides|A=sqrt(s*(s-a)*(s-b)*(s-c))|A~m^2~area;s~m~half the perimeter;a~m~first side;b~m~second side;c~m~third side|a flat triangle; s is half of a+b+c|OpenStax Algebra and Trigonometry 2e, section 10.2 Non-right Triangles: Law of Cosines
geo-inscribed|geometry|Circle inside a triangle|r=A/s|r~m~radius of the inscribed circle;A~m^2~area of the triangle;s~m~half its perimeter|a flat triangle|Wolfram MathWorld, Inradius
geo-circumscribed|geometry|Circle around a triangle|R=a*b*c/(4*A)|R~m~radius of the circumscribed circle;a~m~first side;b~m~second side;c~m~third side;A~m^2~area of the triangle|a flat triangle|Wolfram MathWorld, Circumradius
geo-sector|geometry|Area of a sector|A=r^2*theta/2|A~m^2~area;r~m~radius;theta~rad~angle of the sector|a flat circle|OpenStax Algebra and Trigonometry 2e, section 7.1 Angles
geo-ring|geometry|Area of a ring|A=pi*(R^2-r^2)|A~m^2~area;R~m~outer radius;r~m~inner radius|two circles with one centre|Wolfram MathWorld, Annulus
geo-chord|geometry|Chord of a circle|L=2*r*sin(theta)|L~m~length of the chord;r~m~radius;theta~rad~half the angle at the centre~acute|a flat circle|Wolfram MathWorld, Chord
geo-arc-radius|geometry|Radius from a chord and its height|r=L^2/(8*h)+h/2|r~m~radius;L~m~length of the chord;h~m~height of the arc above the chord|an arc of a circle|Wolfram MathWorld, Circular Segment
geo-ellipse|geometry|Area of an ellipse|A=pi*a*b|A~m^2~area;a~m~semi-major axis;b~m~semi-minor axis|a flat ellipse|Wolfram MathWorld, Ellipse
geo-ellipse-perimeter|geometry|Perimeter of an ellipse, nearly|P=pi*(3*(a+b)-sqrt((3*a+b)*(a+3*b)))|P~m~perimeter;a~m~semi-major axis;b~m~semi-minor axis|the first approximation of Ramanujan, very good unless the ellipse is flat|Wolfram MathWorld, Ellipse
geo-polygon-angle|geometry|Half the central angle of a regular polygon|theta=pi/n|theta~rad~half the angle at the centre over one side;n~1~number of sides|a regular polygon|Wolfram MathWorld, Regular Polygon
geo-polygon|geometry|Area of a regular polygon|A=n*a^2/(4*tan(theta))|A~m^2~area;n~1~number of sides;a~m~length of a side;theta~rad~half the angle at the centre over one side: pi/n~acute|a regular polygon|Wolfram MathWorld, Regular Polygon
geo-polygon-radius|geometry|Circle around a regular polygon|a=2*R*sin(theta)|a~m~length of a side;R~m~radius of the circle through the corners;theta~rad~half the angle at the centre over one side: pi/n~acute|a regular polygon|Wolfram MathWorld, Regular Polygon
geo-distance|geometry|Distance between two points|d=sqrt((x2-x1)^2+(y2-y1)^2)|d~m~distance;x2~m~x of the second point;x1~m~x of the first point;y2~m~y of the second point;y1~m~y of the first point|points in a plane|OpenStax Algebra and Trigonometry 2e, section 2.1 The Rectangular Coordinate Systems and Graphs
sol-box|solids|Volume of a box|V=a*b*c|V~m^3~volume;a~m~length;b~m~width;c~m~height|right angles at every corner|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
sol-box-surface|solids|Surface of a box|S=2*(a*b+b*c+c*a)|S~m^2~surface area;a~m~length;b~m~width;c~m~height|right angles at every corner|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
sol-box-diagonal|solids|Diagonal of a box|d=sqrt(a^2+b^2+c^2)|d~m~diagonal through the inside;a~m~length;b~m~width;c~m~height|right angles at every corner|Wolfram MathWorld, Cuboid
sol-cylinder-surface|solids|Surface of a cylinder|S=2*pi*r*(r+h)|S~m^2~surface area with both ends;r~m~radius;h~m~height|a right circular cylinder|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
sol-tube|solids|Volume of a pipe wall|V=pi*h*(R^2-r^2)|V~m^3~volume of the wall;h~m~length;R~m~outer radius;r~m~inner radius|a right circular tube|Wolfram MathWorld, Cylinder
sol-cone-surface|solids|Side surface of a cone|S=pi*r*sqrt(r^2+h^2)|S~m^2~surface without the base;r~m~radius of the base;h~m~height|a right circular cone|Wolfram MathWorld, Cone
sol-frustum|solids|Volume of a truncated cone|V=pi*h*(r1^2+r1*r2+r2^2)/3|V~m^3~volume;h~m~height;r1~m~radius of the base;r2~m~radius of the top|a right circular cone cut parallel to its base|Wolfram MathWorld, Conical Frustum
sol-pyramid|solids|Volume of a pyramid|V=A*h/3|V~m^3~volume;A~m^2~area of the base;h~m~height|a flat base of any shape|Wolfram MathWorld, Pyramid
sol-pyramid-frustum|solids|Volume of a truncated pyramid|V=h*(A1+A2+sqrt(A1*A2))/3|V~m^3~volume;h~m~height;A1~m^2~area of the base;A2~m^2~area of the top|a pyramid cut parallel to its base|Wolfram MathWorld, Pyramidal Frustum
sol-cap|solids|Volume of a spherical cap|V=pi*h^2*(3*r-h)/3|V~m^3~volume;h~m~height of the cap;r~m~radius of the sphere|a sphere cut by a plane|Wolfram MathWorld, Spherical Cap
sol-cap-surface|solids|Curved surface of a spherical cap|S=2*pi*r*h|S~m^2~surface without the flat side;r~m~radius of the sphere;h~m~height of the cap|a sphere cut by a plane|Wolfram MathWorld, Spherical Cap
sol-torus|solids|Volume of a torus|V=2*pi^2*R*r^2|V~m^3~volume;R~m~distance from the centre to the middle of the tube;r~m~radius of the tube|R is greater than r|Wolfram MathWorld, Torus
sol-torus-surface|solids|Surface of a torus|S=4*pi^2*R*r|S~m^2~surface area;R~m~distance from the centre to the middle of the tube;r~m~radius of the tube|R is greater than r|Wolfram MathWorld, Torus
sol-ellipsoid|solids|Volume of an ellipsoid|V=4*pi*a*b*c/3|V~m^3~volume;a~m~first semi-axis;b~m~second semi-axis;c~m~third semi-axis|an ellipsoid|Wolfram MathWorld, Ellipsoid
sol-shell|solids|Volume of a spherical shell|V=4*pi*(R^3-r^3)/3|V~m^3~volume of the wall;R~m~outer radius;r~m~inner radius|two spheres with one centre|Wolfram MathWorld, Spherical Shell
sol-tetrahedron|solids|Volume of a regular tetrahedron|V=a^3/(6*sqrt(2))|V~m^3~volume;a~m~edge|all edges are equal|Wolfram MathWorld, Regular Tetrahedron" ;

\ ---- private: rows ----

MEMO: _rows ( -- list )
  _table "\n" split [ len 0 > ] filter [ "|" split ] map ;

: _find ( id:str -- list )
  id util:trim-space lower :> n
  n len 0 = [ "give the id of an equation: see eqlib:list" fail-range ] when
  _rows [ 0 nth n = ] filter :> hits
  hits len 0 = [ "no equation " n cat ": see eqlib:list or eqlib:search" cat fail-range ] when
  hits first ;

: _variables ( row:list -- list )
  row 4 nth ";" split [ "~" split ] map ;

: _variable ( row:list name:str -- list )
  name util:trim-space :> n
  row _variables [ 0 nth n = ] filter :> hits
  hits len 0 = [
    row 0 nth " has no variable " cat n cat ": it has " cat
    row _variables [ 0 nth ] map ", " join cat fail-range
  ] when
  hits first ;

: _constant-of ( v:list -- str )
  v len 3 > [ v 3 nth ] [ "" ] if dup "acute" = [ drop "" ] when ;

\ An angle of this kind lies between -90 and 90 degrees.
: _acute? ( v:list -- bool )
  v len 3 > [ v 3 nth "acute" = ] [ false ] if ;

\ ---- listing ----

: _summary ( row:list -- str )
  row 0 nth "  " cat row 2 nth cat ": " cat row 3 nth cat ;

MEMO: _topics ( -- list )
  _rows { } [ 1 nth :> g :> acc acc g contains? [ acc ] [ acc g append ] if ] reduce ;

: _variable-line ( v:list -- str )
  v 0 nth ": " cat v 2 nth cat " [" cat v 1 nth cat "]" cat
  v _constant-of len 0 > [ " (default " cat v _constant-of cat ")" cat ] when ;

: list ( topic:str -- str )
  "The equations of one topic, one to a line as id, title and equation. Empty text lists the topics with how many equations each has: mechanics in kinematics, dynamics, rotation, energy, beams and stress; fluids, gas-flow, heat-transfer and gases-thermodynamics; electrostatics, circuits, magnetism and semiconductors; optics and waves; modern-physics, nuclear and chemistry; geometry and solids. An unknown topic is E_RANGE." doc
  "Equations" category
  topic util:trim-space lower :> g
  g len 0 = [
    _topics [ :> x x "  " cat _rows [ 1 nth x = ] filter len int>str cat ] map "\n" join
  ] [
    _rows [ 1 nth g = ] filter :> hits
    hits len 0 = [ "no topic " g cat ": give empty text to list the topics" cat fail-range ] when
    hits [ _summary ] map "\n" join
  ] if ;

META: list
  use-when "You want to see which equations the library has for a subject, such as circuits or optics." ;
  expects "A topic name, or empty text for the list of topics" ;
  see-also search show ;
;

: _haystack ( row:list -- str )
  row 0 nth " " cat row 1 nth cat " " cat row 2 nth cat " " cat row 3 nth cat " " cat
  row _variables [ 2 nth ] map " " join cat lower ;

: search ( query:str -- str )
  "The equations whose id, topic, title, text or variable descriptions hold the text, whatever its case, one to a line as id, title and equation; a line says so when none does. Empty text is E_RANGE." doc
  "Equations" category
  query util:trim-space lower :> want
  want len 0 = [ "give a word to search for, such as pressure" fail-range ] when
  _rows [ _haystack want index-of 0 >= ] filter :> hits
  hits len 0 = [ "no equation matches " want cat ] [ hits [ _summary ] map "\n" join ] if ;

META: search
  use-when "You know what you want to calculate, such as pressure or wavelength, and want the equations that hold it." ;
  expects "A word, such as pressure" ;
  see-also list show ;
;

: show ( id:str -- str )
  "One equation: its id and title, the equation, each variable with its meaning and SI unit (and the constant it defaults to), the conditions under which it holds and the source. The id is read without regard to case; an unknown or empty one is E_RANGE." doc
  "Equations" category
  id _find :> row
  { row 0 nth "  " cat row 2 nth cat row 3 nth }
  row _variables [ _variable-line ] map cat
  "holds when: " row 5 nth cat append
  "source: " row 6 nth cat append
  "\n" join ;

META: show
  use-when "You have the id of an equation and want its variables, units, conditions and source." ;
  expects "An equation id such as kin-velocity" ;
  see-also solve evaluate ;
;

\ ---- solving ----

: solve ( id:str var:str -- str )
  "An equation of the library solved for one of its variables, by solving:isolate: every branch, one to a line, with the conditions it needs after 'if', then the conditions under which the equation holds. An unknown id or variable is E_RANGE, as is a form solving:isolate cannot invert." doc
  "Equations" category
  id _find :> row
  row var _variable 0 nth :> v
  row 3 nth v solving:isolate "\nholds when: " cat row 5 nth cat ;

META: solve
  use-when "You want an equation of the library rearranged for one of its letters." ;
  param var "The variable to solve for, as eqlib:show names it." ;
  expects "An equation id such as kin-velocity" ;
  see-also show evaluate ;
;

\ ---- evaluating: values in, numbers in coherent SI, value out ----

: _qty-in ( x:ext{qty} -- ext{qty} ) x ;

: _has? ( t:str s:str -- bool )
  t s index-of 0 >= ;

: _trig? ( eq:str -- bool )
  eq "sin(" _has? eq "cos(" _has? or eq "tan(" _has? or ;

\ The number that converts radians to the angle unit of the run.
: _turn ( -- num )
  math:angle "deg" = [ 180.0 pi / ] [ 1.0 ] if ;

: _offset? ( t:str -- bool )
  t "[degC]" _has? t "[degF]" _has? or ;

\ The base units and the constants of the constants pack, which are units too (eV, m_e).
MEMO: _lib ( -- ext{unitlib} )
  unitlib:base constants:lib unitlib:merge ;

\ The quantity that a value text writes, its unit read in _lib: the number is read by itself, then given the unit.
: _quantity-in ( t:str -- any )
  t "[" index-of :> at
  at 0 >= t "]" ends-with? and [
    t 0 at slice "[1]" cat _qty-in qty:value t at 1 + t len 1 - slice _lib qty:make-with
  ] [ t _qty-in ] if ;

\ The number of the value text in the unit of the variable v. A temperature difference takes no offset unit.
: _number-in ( t:str v:list -- num )
  v 0 nth :> name
  v 1 nth :> unit
  t "[" _has? :> bracket
  unit "1" <> bracket not and [
    "give " name cat " a unit, such as 1[" cat unit cat "]" cat fail-range
  ] when
  v 2 nth "change of" _has? v 2 nth "difference" _has? or t _offset? and [
    name " is a difference of temperatures: give it in K" cat fail-range
  ] when
  bracket [ t ] [ t "[1]" cat ] if _quantity-in unit _lib qty:convert-with qty:value math:>num ;

: _constant-number ( name:str unit:str -- num )
  name _lib qty:const unit _lib qty:convert-with qty:value math:>num ;

\ One name=value item added to the record of given texts.
: _given ( acc:record item:str row:list var:str -- record )
  item "=" index-of :> at
  at 0 < [ "write each value as name=value, such as v0=3[m/s]" fail-range ] when
  item 0 at slice util:trim-space :> name
  item at 1 + item len slice util:trim-space :> text
  row name _variable drop
  name var = [ name " is the variable to find, so give it no value" cat fail-range ] when
  acc name has-key? [ name " is given twice" cat fail-range ] when
  text len 0 = [ name " has no value" cat fail-range ] when
  acc name text put ;

: _givens ( t:str row:list var:str -- record )
  t "\n" split ";" join ";" split "," join "," split [ util:trim-space ] map [ len 0 > ] filter
  { } >record [ :> item :> acc acc item row var _given ] reduce ;

\ The number of the variable v: given, or from its constant.
: _known ( v:list given:record trig:bool -- num )
  v 0 nth :> name
  v 1 nth :> unit
  given name has-key? [ given name get v _number-in ] [ v _constant-of unit _constant-number ] if
  unit "rad" = trig and [ _turn * ] when ;

: _missing ( row:list given:record var:str -- list )
  row _variables [
    :> v
    v 0 nth :> name
    name var <> given name has-key? not and v _constant-of len 0 = and
  ] filter [ 0 nth ] map ;

: _environment ( row:list given:record var:str -- record )
  row 3 nth _trig? :> trig
  row _variables [ 0 nth var <> ] filter { } >record [
    :> v
    :> env
    env v 0 nth v given trig _known put
  ] reduce ;

\ The real part of a value that is real to rounding, else false.
: _real ( x:any -- any )
  x math:re math:>num :> re
  x math:im math:>num abs re abs 1.0e-9 * 1.0e-12 + <= [ re ] [ false ] if ;

: _value ( x:any env:record -- any )
  [ x env sym:eval math:>num _real ] [ drop false ] try ;

: _close? ( a:num b:num -- bool )
  a b - abs :> d
  d a abs b abs max 1.0e-7 * <= a abs 1.0e-12 < b abs 1.0e-12 < and or ;

\ Whether the value satisfies the equation: the two sides agree.
: _holds? ( eq:str var:str value:num env:record -- bool )
  env var value put :> at
  eq "=" split :> sides
  sides 0 nth sym:parse at _value :> l
  sides 1 nth sym:parse at _value :> r
  l type "bool" = r type "bool" = or [ false ] [ l r _close? ] if ;

\ name = value[unit], in the unit of the variable, or in the unit `to`.
: _result-line ( value:num var:str unit:str to:str -- str )
  var " = " cat
  to len 0 = [
    value solve:number-text cat unit "1" = [ ] [ "[" cat unit cat "]" cat ] if
  ] [
    value unit _lib qty:make-with to _lib qty:convert-with :> q
    q qty:value math:>num solve:number-text cat
    q qty:unit :> u
    u "1" = [ ] [ "[" cat u cat "]" cat ] if
  ] if ;

: _replace ( t:str a:str b:str -- str )
  t a split b join ;

: _branch-values ( eq:str var:str env:record -- list )
  eq sym:parse var solve:isolate :> res
  res "status" get "solutions" <> [
    "the equation does not fix " var cat fail-range
  ] when
  res "solutions" get { } [
    :> b
    :> found
    b "value" get :> x
    x env _value :> y
    y type "bool" = [ found ] [
      eq var y env _holds? found y contains? not and [ found y append ] [ found ] if
    ] if
  ] reduce ;

\ ---- angles: the call that holds the unknown angle is solved for first, then inverted ----

\ The angles, in the unit of the run, whose sine, cosine or tangent is u.
: _inverse ( f:str u:num -- list )
  f "(u_)" cat "a" swap cat sym:parse { { "u_" u } } >record _value :> a
  a type "bool" = [ { } ] [
    f {
      "sin" [ { a solve:half-turn a - } ]
      "cos" [ { a a neg } ]
      [ { a } ]
    } case
  ] if ;

\ The first call sin(v), cos(v), tan(v) or one of 2*v that the equation holds, as { function call factor }.
: _calls ( eq:str v:str -- list )
  { "sin" "cos" "tan" } [ :> f { { f f "(" cat v cat ")" cat 1.0 } { f f "(2*" cat v cat ")" cat 2.0 } } ] map
  { } [ cat ] reduce [ 1 nth eq swap index-of 0 >= ] filter ;

: _angle-values ( eq:str v:str env:record -- list )
  eq v _calls :> calls
  calls len 0 = [ "the angle " v cat " is not in a form that can be inverted" cat fail-range ] when
  calls first :> call
  eq call 1 nth "u_" _replace :> other
  other v _calls len 0 > [
    "cannot isolate " v cat ": it stands in more than one function" cat fail-range
  ] when
  other "u_" env _branch-values { } [
    :> u
    :> found
    found call 0 nth u _inverse [ call 2 nth / ] map cat
  ] reduce
  [ :> y eq v y env _holds? ] filter ;

\ An angle of a trigonometric equation is computed in the unit of the run.
: _to-radians ( x:num row:list unit:str -- num )
  unit "rad" = row 3 nth _trig? and [ x _turn / ] [ x ] if ;

\ Whether the equation is solved for an angle, by the call that holds it.
: _angle? ( eq:str unit:str -- bool )
  unit "rad" = eq _trig? and ;

\ The numbers, in the unit of the variable, that remain of candidates that satisfy the equation.
: _kept-numbers ( found:list row:list target:list -- list )
  target 0 nth :> v
  target 1 nth :> unit
  found len 0 = [ "no real value of " v cat " satisfies the equation with these values" cat fail-range ] when
  found [ row unit _to-radians ] map target _acute? [ [ abs pi 2.0 / <= ] filter ] when :> kept
  kept len 0 = [ "no value of " v cat " between -90 and 90 degrees satisfies the equation" cat fail-range ] when
  kept ;

\ The numbers of the other variables, all of which are needed.
: _environment-of ( values:str row:list v:str -- record )
  values row v _givens :> given
  row given v _missing :> missing
  missing len 0 > [ "give a value for " missing ", " join cat fail-range ] when
  row given v _environment ;

: evaluate ( values:str id:str var:str to:str="" -- str )
  "The value of one variable of an equation from the others, given as name=value with units, separated by commas, semicolons or lines: v0=3[m/s], a=2[m/s^2], t=4[s]. A constant of the equation (g, G, c, h, R, b) takes its standard value unless it is given. A unit may be any of the base library or a constant of constants:lib, such as eV. Units are converted and checked (E_UNITS); a value without a unit, a missing or unknown name, or a case with no real solution is E_RANGE. Each real solution is put back into the equation and listed, one to a line, in the unit of the variable or in the unit `to`; results are decimals. For an equation with a sine or cosine only the principal angles are given." doc
  "Equations" category
  id _find :> row
  row var _variable :> target
  target 0 nth :> v
  target 1 nth :> unit
  values row v _environment-of :> env
  row 3 nth :> eq
  eq unit _angle? [ eq v env _angle-values ] [ eq v env _branch-values ] if
  row target _kept-numbers [ v unit to util:trim-space _result-line ] map "\n" join ;

META: evaluate
  use-when "You know all but one quantity of a physics or geometry formula and want the missing one, with units checked." ;
  param id "The id of the equation, such as kin-velocity (see eqlib:list)." ;
  param var "The variable to find." ;
  param to "A unit to write the result in, such as km/h; empty means the SI unit of the variable." ;
  expects "Values such as v0=3[m/s], a=2[m/s^2], t=4[s]" ;
  see-also show solve ;
;

\ ---- words for eqform, the engine of the solver form ----

: rows ( -- list )
  "Every equation as a list: id, topic, title, equation, variables, conditions and source." doc
  "Equations" category
  _rows ;

META: rows
  helper ;
;

: variables ( id:str -- list )
  "The variables of an equation, each as a list: name, unit, description and the name of its constant or empty text." doc
  "Equations" category
  id _find _variables [ :> v { v 0 nth v 1 nth v 2 nth v _constant-of } ] map ;

META: variables
  helper ;
;

: units ( -- ext{unitlib} )
  "The units a value may have here: the base units and the constants of constants:lib." doc
  "Equations" category
  _lib ;

META: units
  helper ;
;

: quantity ( t:str -- any )
  "The quantity that a text such as 3[m/s] or 5[eV] writes, with its unit read in eqlib:units." doc
  "Equations" category
  t util:trim-space _quantity-in ;

META: quantity
  helper ;
;

: number ( t:str v:list -- num )
  "The number that a text such as 3[ft] writes in the unit of a variable { name unit description constant }; empty text takes the constant of the variable." doc
  "Equations" category
  t len 0 = [ v 3 nth v 1 nth _constant-number ] [ t v _number-in ] if ;

META: number
  helper ;
;

: numbers ( values:str id:str var:str search:quot -- record )
  "What eqlib:evaluate finds, as { values unit method }: decimals in the unit of the variable. The method is formula. When the equation cannot be solved for the variable by a formula, the quotation gets the equation, the variable, the numbers of the others and the unit that it is to search in, gives one number, and the method is search." doc
  "Equations" category
  id _find :> row
  row var _variable :> target
  target 0 nth :> v
  target 1 nth :> unit
  values row v _environment-of :> env
  row 3 nth :> eq
  eq unit _angle? :> angle
  [ angle [ eq v env _angle-values ] [ eq v env _branch-values ] if ]
  [ drop angle [ false ] [ [ eq v solving:isolate drop true ] [ drop false ] try ] if [ { } ] [ false ] if ] try :> found
  found type "bool" = [
    { eq v env angle math:angle "deg" = and [ "deg" ] [ unit ] if search call } row target _kept-numbers "search"
  ] [
    found row target _kept-numbers "formula"
  ] if :> method :> kept
  { { "values" kept } { "unit" unit } { "method" method } } >record ;

META: numbers
  helper ;
;
