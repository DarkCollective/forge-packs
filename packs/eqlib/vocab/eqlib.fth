\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ eqlib: an equation library over the qty, symbolic, solving and constants packs (MATH.md M5.6). The equations are
\ Forge's own selection of standard textbook relations, with their own names, grouping and descriptions. Each cites the
\ section of an OpenStax textbook (openstax.org) that treats the subject; no calculator's equation library was used.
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
en-kinetic|energy|Kinetic energy|K=m*v^2/2|K~J~kinetic energy;m~kg~mass;v~m/s~speed|speeds far below that of light|OpenStax University Physics Volume 1, section 7.2 Kinetic Energy
en-gravity|energy|Potential energy in uniform gravity|U=m*g*h|U~J~potential energy;m~kg~mass;g~m/s^2~acceleration of free fall~g_n;h~m~height above the reference level|the height is small beside the radius of the planet|OpenStax University Physics Volume 1, section 8.1 Potential Energy of a System
en-spring|energy|Energy stored in a spring|U=k*x^2/2|U~J~elastic potential energy;k~N/m~spring constant;x~m~stretch or compression|within the elastic limit|OpenStax University Physics Volume 1, section 8.1 Potential Energy of a System
en-work|energy|Work of a constant force|W=F*d*cos(theta)|W~J~work;F~N~force;d~m~distance moved;theta~rad~angle between force and motion|the force is constant and the path straight|OpenStax University Physics Volume 1, section 7.1 Work
en-power|energy|Average power|P=W/t|P~W~average power;W~J~work done;t~s~time|an average over the time t|OpenStax University Physics Volume 1, section 7.4 Power
en-rotation|energy|Kinetic energy of rotation|K=Ic*omega^2/2|K~J~kinetic energy;Ic~kg*m^2~moment of inertia about the axis;omega~rad/s~angular speed|a rigid body turning about a fixed axis|OpenStax University Physics Volume 1, section 10.4 Moment of Inertia and Rotational Kinetic Energy
en-escape|energy|Escape speed|v=sqrt(2*G*M/r)|v~m/s~escape speed;G~m^3/(kg*s^2)~gravitational constant~G_N;M~kg~mass of the body left;r~m~distance from its centre|no air resistance and no other bodies|OpenStax University Physics Volume 1, section 13.3 Gravitational Potential Energy and Total Energy
en-rest|energy|Rest energy|E=m*c^2|E~J~rest energy;m~kg~rest mass;c~m/s~speed of light in vacuum~c0|a body at rest|OpenStax University Physics Volume 3, section 5.9 Relativistic Energy
fl-density|fluids|Density|rho=m/V|rho~kg/m^3~density;m~kg~mass;V~m^3~volume|a uniform body|OpenStax University Physics Volume 1, section 14.1 Fluids, Density, and Pressure
fl-pressure|fluids|Pressure of a force|pr=F/A|pr~Pa~pressure;F~N~force normal to the surface;A~m^2~area|the force is spread evenly|OpenStax University Physics Volume 1, section 14.1 Fluids, Density, and Pressure
fl-hydrostatic|fluids|Pressure at a depth|pr=p0+rho*g*h|pr~Pa~absolute pressure;p0~Pa~pressure at the surface;rho~kg/m^3~density of the fluid;g~m/s^2~acceleration of free fall~g_n;h~m~depth|a fluid at rest of constant density|OpenStax University Physics Volume 1, section 14.1 Fluids, Density, and Pressure
fl-buoyancy|fluids|Buoyant force|Fb=rho*g*V|Fb~N~buoyant force;rho~kg/m^3~density of the fluid;g~m/s^2~acceleration of free fall~g_n;V~m^3~volume of fluid displaced|a fluid at rest of constant density|OpenStax University Physics Volume 1, section 14.4 Archimedes' Principle and Buoyancy
fl-continuity|fluids|Continuity of flow|A1*v1=A2*v2|A1~m^2~first cross-section;v1~m/s~speed at the first;A2~m^2~second cross-section;v2~m/s~speed at the second|steady flow of an incompressible fluid|OpenStax University Physics Volume 1, section 14.5 Fluid Dynamics
fl-bernoulli|fluids|Bernoulli equation|p1+rho*v1^2/2+rho*g*y1=p2+rho*v2^2/2+rho*g*y2|p1~Pa~pressure at point 1;v1~m/s~speed at point 1;y1~m~height of point 1;p2~Pa~pressure at point 2;v2~m/s~speed at point 2;y2~m~height of point 2;rho~kg/m^3~density of the fluid;g~m/s^2~acceleration of free fall~g_n|steady, incompressible flow without viscosity, along a streamline|OpenStax University Physics Volume 1, section 14.6 Bernoulli's Equation
fl-poiseuille|fluids|Flow through a narrow pipe|Q=pi*r^4*dp/(8*eta*L)|Q~m^3/s~volume flow rate;r~m~inner radius;dp~Pa~pressure drop;eta~Pa*s~viscosity;L~m~length of the pipe|laminar flow of a Newtonian fluid in a round pipe|OpenStax University Physics Volume 1, section 14.7 Viscosity and Turbulence
fl-reynolds|fluids|Reynolds number of pipe flow|Re=2*rho*v*r/eta|Re~1~Reynolds number;rho~kg/m^3~density of the fluid;v~m/s~mean speed;r~m~inner radius;eta~Pa*s~viscosity|flow in a round pipe|OpenStax University Physics Volume 1, section 14.7 Viscosity and Turbulence
fl-stokes|fluids|Stokes drag on a sphere|Fd=6*pi*eta*r*v|Fd~N~drag force;eta~Pa*s~viscosity;r~m~radius of the sphere;v~m/s~speed|slow, laminar flow around a smooth sphere|OpenStax University Physics Volume 1, section 6.4 Drag Force and Terminal Speed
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
geo-circle-area|geometry|Area of a circle|A=pi*r^2|A~m^2~area;r~m~radius|a flat circle|OpenStax Prealgebra 2e, section 9.5 Solve Geometry Applications: Circles and Irregular Figures
geo-circumference|geometry|Circumference of a circle|Cc=2*pi*r|Cc~m~circumference;r~m~radius|a flat circle|OpenStax Prealgebra 2e, section 9.5 Solve Geometry Applications: Circles and Irregular Figures
geo-sphere-volume|geometry|Volume of a sphere|V=4*pi*r^3/3|V~m^3~volume;r~m~radius|a sphere|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
geo-sphere-area|geometry|Surface of a sphere|A=4*pi*r^2|A~m^2~surface area;r~m~radius|a sphere|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
geo-cylinder|geometry|Volume of a cylinder|V=pi*r^2*h|V~m^3~volume;r~m~radius of the base;h~m~height|a right circular cylinder|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
geo-cone|geometry|Volume of a cone|V=pi*r^2*h/3|V~m^3~volume;r~m~radius of the base;h~m~height|a circular cone|OpenStax Prealgebra 2e, section 9.6 Solve Geometry Applications: Volume and Surface Area
geo-triangle|geometry|Area of a triangle|A=b*h/2|A~m^2~area;b~m~base;h~m~height on that base|a flat triangle|OpenStax Prealgebra 2e, section 9.4 Use Properties of Rectangles, Triangles, and Trapezoids
geo-pythagoras|geometry|Pythagorean theorem|c^2=a^2+b^2|c~m~hypotenuse;a~m~one leg;b~m~other leg|a right triangle|OpenStax Prealgebra 2e, section 9.3 Use Properties of Angles, Triangles, and the Pythagorean Theorem
geo-cosines|geometry|Law of cosines|c^2=a^2+b^2-2*a*b*cos(gamma)|c~m~side opposite gamma;a~m~second side;b~m~third side;gamma~rad~angle between a and b|a flat triangle|OpenStax Algebra and Trigonometry 2e, section 10.2 Non-right Triangles: Law of Cosines
geo-sines|geometry|Law of sines|a/sin(alpha)=b/sin(beta)|a~m~side opposite alpha;alpha~rad~angle opposite a;b~m~side opposite beta;beta~rad~angle opposite b|a flat triangle|OpenStax Algebra and Trigonometry 2e, section 10.1 Non-right Triangles: Law of Sines" ;

\ ---- private: rows ----

: _trim ( t:str -- str )
  t [ space? ] trim-start [ space? ] trim-end ;

MEMO: _rows ( -- list )
  _table "\n" split [ len 0 > ] filter [ "|" split ] map ;

: _find ( id:str -- list )
  id _trim lower :> n
  n len 0 = [ "give the id of an equation: see eqlib:list" fail-range ] when
  _rows [ 0 nth n = ] filter :> hits
  hits len 0 = [ "no equation " n cat ": see eqlib:list or eqlib:search" cat fail-range ] when
  hits first ;

: _variables ( row:list -- list )
  row 4 nth ";" split [ "~" split ] map ;

: _variable ( row:list name:str -- list )
  name _trim :> n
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
  "The equations of one topic, one to a line as id, title and equation. Empty text lists the topics with how many equations each has: kinematics, dynamics, energy, fluids, circuits, optics, waves, gases-thermodynamics and geometry. An unknown topic is E_RANGE." doc
  "Equations" category
  topic _trim lower :> g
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
  query _trim lower :> want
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
  item 0 at slice _trim :> name
  item at 1 + item len slice _trim :> text
  row name _variable drop
  name var = [ name " is the variable to find, so give it no value" cat fail-range ] when
  acc name has-key? [ name " is given twice" cat fail-range ] when
  text len 0 = [ name " has no value" cat fail-range ] when
  acc name text put ;

: _givens ( t:str row:list var:str -- record )
  t "\n" split ";" join ";" split "," join "," split [ _trim ] map [ len 0 > ] filter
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

: _number-text ( x:num -- str )
  x value:to-text :> t
  t ".0" ends-with? [ t 0 t len 2 - slice ] [ t ] if ;

\ name = value[unit], in the unit of the variable, or in the unit `to`.
: _result-line ( value:num var:str unit:str to:str -- str )
  var " = " cat
  to len 0 = [
    value _number-text cat unit "1" = [ ] [ "[" cat unit cat "]" cat ] if
  ] [
    value unit _lib qty:make-with to _lib qty:convert-with :> q
    q qty:value math:>num _number-text cat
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

: _half-turn ( -- num )
  math:angle "deg" = [ 180.0 ] [ pi ] if ;

\ The angles, in the unit of the run, whose sine, cosine or tangent is u.
: _inverse ( f:str u:num -- list )
  f "(u_)" cat "a" swap cat sym:parse { { "u_" u } } >record _value :> a
  a type "bool" = [ { } ] [
    f {
      "sin" [ { a _half-turn a - } ]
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
  other "sin(" v cat ")" cat _has? other "cos(" v cat ")" cat _has? or [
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
  row target _kept-numbers [ v unit to _trim _result-line ] map "\n" join ;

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
  t _trim _quantity-in ;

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
