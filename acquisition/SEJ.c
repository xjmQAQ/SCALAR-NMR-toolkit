
/*  s2pul - standard two-pulse sequence */

#include <standard.h>
#include <chempack.h>

static int ph1[4] = {0,1,1,0}; /* 0110: existing TOCSY phase */
static int ph2[4] = {0,0,2,2}; /* 0022: sel=4/5 optional COSY pulse */
static int ph3[4] = {0,2,0,2}; /* 0202: legacy receiver cycle */
static int ph4[4] = {0,2,2,0}; /* 0220: existing presaturation phase */
static int ph5[4] = {0,0,1,1}; /* 0011: existing COSY phase */
static int ph6[4] = {0,2,2,0}; /* 0220: legacy phase table, not the combined receiver */

/* TSETSE phase cycle used when sel=4 or sel=5. */
static int ph7[32] = {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2};
static int ph8[32] = {0,1,0,1,0,1,0,1,2,3,2,3,2,3,2,3,1,2,1,2,1,2,1,2,3,0,3,0,3,0,3,0};
static int ph9[32] = {0,0,3,3,2,2,1,1,0,0,3,3,2,2,1,1,0,0,3,3,2,2,1,1,0,0,3,3,2,2,1,1};
static int ph10[4] = {0,0,1,1};
static int ph11[32] = {0,2,3,1,2,0,1,3,0,2,3,1,2,0,1,3,2,0,1,3,0,2,3,1,2,0,1,3,0,2,3,1};
static int ph12[4] = {0,1,0,1}; /* sel=5 spatial 180 phase */

void pulsesequence()
{
 /* new parameters to form Spatial-encoding 20130320 */
	double Ge,GE,Ga,GA,CS,cosy,TOCSY;
 	double pdur,ppwr,ppg,purge;
 	double np1,np2;
 	double mix,mix1,mixT;
	double stof,f1tof,f2tof,tof1;
 	double acqdel,retdly,gstab,gstab0,gzlvl2,gzlvl7,gzlvl8,gt2,gt1,gzlvl3,pp,tau2,tau3,p3pwr; 
 	double purgex,ppgx,pathsel,EPSI,sel,OC,pw_sel,pwr_sel,pw_sel2,pwr_sel2,pw180_bb1,pw180_bb2,pw180_a,pwr180_bb1,pwr180_bb2,pwr180_a;
 	double pw_oc1,pwr_oc1,pwrf_oc1,pw_oc2,pwr_oc2,pwrf_oc2;
 	char   ppat[MAXSTR],shp_sel[MAXSTR],shp_sel2[MAXSTR],shp_oc1[MAXSTR],shp_oc2[MAXSTR];
 	int     i=1;

 	Ge=getval("Ge");           // encoding gradient
 	GE=getval("GE");           // extra GE for compensating Ge
 	Ga=getval("Ga");           // decoding gradient
 	GA=getval("GA");           // extra GA for compensating Ga
        CS=getval("CS");
	cosy=getval("cosy");
	EPSI=getval("EPSI");
	TOCSY=getval("TOCSY");
	tau2=getval("tau2");
	tau3=getval("tau3");
	pp=getval("pp");
	p3pwr=getval("p3pwr");

 	pdur=getval("pdur");       // time of chirp pi pulse
 	ppwr=getval("ppwr");       // power of chirp pi pulse
 	ppg=getval("ppg");         // gradient of purge
 	purge=getval("purge");     // duration of purge

 	np1=getval("np1");	       // (np1+7)/2 is indirect data point number 
 	np2=getval("np2");  

 	mix=getval("mix");
 	mix1=getval("mix1");
	mixT=getval("mixT");
	gstab=getval("gstab");
	gstab0=getval("gstab0");
	gzlvl7=getval("gzlvl7");
	gzlvl8=getval("gzlvl8");
	gzlvl2=getval("gzlvl2");
	gzlvl3=getval("gzlvl3");
	gt2=getval("gt2");
	gt1=getval("gt1");

 	stof=getval("stof");
 	f1tof=getval("f1tof");
 	f2tof=getval("f2tof");
	tof1=getval("tof1");

 	acqdel=getval("acqdel");   // acquisition delay	
 	retdly=getval("retdly");
 	purgex=getval("purgex");
 	ppgx=getval("ppgx");
        pathsel=getval("pathsel");
	sel = getval("sel"),
	pw_sel = getval("pw_sel"),
	pwr_sel = getval("pwr_sel"),
	pw180_bb1 = getval("pw180_bb1"),
	pw180_bb2 = getval("pw180_bb2"),
	pw180_a = getval("pw180_a"),
	pwr180_bb1 = getval("pwr180_bb1"),
	pwr180_bb2 = getval("pwr180_bb2"),
	pwr180_a = getval("pwr180_a"),


 	getstr("ppat",ppat);
	getstr("shp_sel",shp_sel);

	if ((sel==4) || (sel==5))
	{
		OC = getval("OC");
		pw_sel2 = getval("pw_sel2");
		pwr_sel2 = getval("pwr_sel2");
		pw_oc1 = getval("pw_oc1");
		pwr_oc1 = getval("pwr_oc1");
		pwrf_oc1 = getval("pwrf_oc1");
		pw_oc2 = getval("pw_oc2");
		pwr_oc2 = getval("pwr_oc2");
		pwrf_oc2 = getval("pwrf_oc2");
		getstr("shp_sel2",shp_sel2);
		getstr("shp_oc1",shp_oc1);
		getstr("shp_oc2",shp_oc2);
	}

	if ((sel==2) || (sel==4) || (sel==5))
	{
		if (((cosy!=0) && (cosy!=1)) || ((TOCSY!=0) && (TOCSY!=1)))
			abort_message("sel=2/4/5 requires cosy and TOCSY to be 0 or 1");
		if ((cosy==1) && (TOCSY==1))
			abort_message("sel=2/4/5: enable COSY or TOCSY, not both");
		if (CS!=0)
			abort_message("sel=2/4/5 phase cycle requires CS=0");
	}

        //serve as phase-circling
 	settable(t1,4,ph1);
 	settable(t2,4,ph2);
  	settable(t3,4,ph3);
  	settable(t4,4,ph4);
  	settable(t5,4,ph5);
  	settable(t6,4,ph6);
	settable(t7,32,ph7);
	settable(t8,32,ph8);
	settable(t9,32,ph9);
	settable(t10,4,ph10);
	settable(t11,32,ph11);
	settable(t12,4,ph12);
 
  	getelem(t1,ct,v1);
  	getelem(t2,ct,v2);
	getelem(t3,ct,v3);
  	getelem(t4,ct,v4);
  	getelem(t5,ct,v5);
  	getelem(t6,ct,v6);
	getelem(t10,ct,v10);
	getelem(t12,ct,v12);

	getelem(t7,ct,v7);
	getelem(t8,ct,v8);
	getelem(t9,ct,v9);

	if ((sel==4) || (sel==5))
	{
		/* Compact 32-step cycle: all tables use ct.
		 * R=ph11; sel=4 already includes the layer pulse in R.
		 * sel=5 adds a layer 180: receiver becomes 2*v12-R.
		 * COSY SQ reversal: receiver becomes 2*v2-receiver.
		 * Common-phase TOCSY storage/recovery adds no target-path phase.
		 * This compact cycle is not the independent 32-by-4 filter.
		 */
		getelem(t11,ct,oph);
		if (sel==5)
		{
			sub(zero,oph,oph);
			add(oph,v12,oph);
			add(oph,v12,oph);
		}
		if (cosy==1)
		{
			sub(zero,oph,oph);
			add(oph,v2,oph);
			add(oph,v2,oph);
		}
		mod4(oph,oph);
	}
	else
	{
		if (sel==2)
		{
			/* Existing RF phases: preselection 180=v1 (0110), layer 180=0.
			 * Direct EPSI: -2*v1 = 2*v1 (mod 4), giving 0220.
			 * COSY SQ reversal contributes 2*v2; v2=0022 gives 0000.
			 * TOCSY 90(0)-mix(0)-90(v2) stored path adds v2, giving 0202.
			 * A complete receiver cycle is four scans; nt=1 remains allowed.
			 */
			dbl(v1,oph);
			if (cosy==1)
			{
				add(oph,v2,oph);
				add(oph,v2,oph);
			}
			else if (TOCSY==1)
				add(oph,v2,oph);
			mod4(oph,oph);
		}
		else
  		getelem(t3,ct,oph);
	}

/* new parameter definition ends...     */

   /* equilibrium period */
   status(A);
   if (satmode[0] == 'y')
     {
        if ((d1-satdly) > 0.02)
                delay(d1-satdly);
        else
                delay(0.02);
	if (getflag("slpsat"))
	     {
		shaped_satpulse("relaxD",satdly,v4);
               	if (getflag("prgflg"))
                   shaped_purge(v1,v4,v18,v19);
             }

	else
	     {
        	satpulse(satdly,v4,rof1,rof1);
		//if (getflag("prgflg"))
		   //purge(v1,v6,v18,v19);
	     }
     }
   else
        delay(d1);

   /* --- tau delay --- */
   status(B);
	if(sel==0)  
	{

		obspower(tpwr);
		rgpulse(pw,zero,rof1,rof2);
/*
		obsoffset(tof1);
		obspower(37);
		shaped_pulse("rsnob1500",0.12,zero,rof1,rof1);
*/
	} 
	
	if(sel==1)
	{

		obsoffset(tof);
		obspower(tpwr);
		rgpulse(pw,zero,rof1,rof2);

		delay(20e-6);
		obsoffset(tof);
		zgradpulse(gzlvl2,gt1);
		obspower(pwr_sel);
		delay(20e-6);
		rgradient('z',Ge);
		shaped_pulse(shp_sel,pw_sel,v1,rof1,rof1);
		rgradient('z',0);
		delay(20e-6);
		zgradpulse(gzlvl2,gt1);

	}

	if(sel==2)
	{

		obsoffset(tof);
		obspower(tpwr);
		rgpulse(pw,zero,rof1,rof2);

		zgradpulse(gzlvl2+2600,gt1);
		delay(20e-6);
		obsoffset(tof);
		obspower(12);
		shaped_pulse("3mol",0.0617,v1,rof1,rof1);
		delay(20e-6);
		zgradpulse(gzlvl2+2600,gt1);

		delay(20e-6);
		obsoffset(tof1);
		zgradpulse(gzlvl2,gt1);
		obspower(pwr_sel);
		delay(20e-6);
		rgradient('z',Ge);
		shaped_pulse(shp_sel,pw_sel,zero,rof1,rof1);
		rgradient('z',0);
		delay(20e-6);
		zgradpulse(gzlvl2,gt1);

	}
	if(sel==3)
	{
		obsoffset(tof1);
		obspower(tpwr);
		rgpulse(pw,v6,rof1,rof2);
		delay(20e-6);
		obspower(pwr180_bb1);
		delay(gstab0);
		delay(rof2);
		rgradient('z',gzlvl7);
		shaped_pulse("wurst50000-35",0.035,zero,rof1,rof1);	
		rgradient('z',0.0);
		delay(gstab0);
/*
		obspower(pwr180_a);
        	zgradpulse(gzlvl2,gt2);
	rgradient('x',gzlvl2);
	delay(gt2);
	rgradient('x',0.0);	

        	delay(gstab);
		rgradient('z',Ge);
		shaped_pulse("rsnob100",0.0185,zero,rof1,rof1);	
		rgradient('z',0);
		delay(gstab0);
       	zgradpulse(gzlvl2,gt2);

	rgradient('x',gzlvl2);
	delay(gt2);
	rgradient('x',0.0);	
*/
        	delay(gstab);


		obspower(pwr180_bb2);
	//delay(gstab0);
		rgradient('z',gzlvl8);
		shaped_pulse("wurst50000-35",0.035,zero,rof1,rof1);	
		rgradient('z',0.0);
	}

	/*
	 * sel=4: the layer pulse supplies the second TSETSE inversion.
	 * sel=5: complete TSETSE followed by an additional spatial 180.
	 * Both support direct readout or one optional COSY/TOCSY module.
	 */
	if((sel==4) || (sel==5))
	{
		obsoffset(tof);
		obspower(tpwr);
		obspwrf(4095.0);
		rgpulse(pw,v7,rof1,rof2);
		delay(20.0e-6);

		zgradpulse(gzlvl2+2600,gt1);
		delay(gstab0);
		obspower(9);
		shaped_pulse("menthol-1-9",0.0617,v8,rof1,rof1);
		delay(gstab0);
		zgradpulse(gzlvl2+2600,gt1);
		delay(gstab);

		if(OC==1)
		{
			obspower(pwr_oc1);
			obspwrf(pwrf_oc1);
			shaped_pulse(shp_oc1,pw_oc1,v7,rof1,rof1);
		}
		else
		{
			obspower(tpwr);
			obspwrf(4095.0);
			rgpulse(pw,v7,rof1,rof1);
		}

		delay(20.0e-6);

		if(OC==1)
		{
			obspower(pwr_oc2);
			obspwrf(pwrf_oc2);
			shaped_pulse(shp_oc2,pw_oc2,v9,rof1,rof1);
		}
		else
		{
			obspower(tpwr);
			obspwrf(4095.0);
			rgpulse(pw,v9,rof1,rof1);
		}

		delay(20.0e-6);

		if(sel==5)
		{
			zgradpulse(gzlvl2+1300,gt1);
			delay(gstab0);
			obspower(9);
			obspwrf(4095.0);
			shaped_pulse("menthol-1-9",0.0617,v7,rof1,rof1);
			delay(gstab0);
			zgradpulse(gzlvl2+1300,gt1);
			delay(gstab);

			obspower(tpwr);
			obspwrf(4095.0);
		}
	

	if(sel!=5)
		hsdelay(d2);

/*  chirp pulse for encoding 20130320 */
	if(sel!=5)
		delay(mix1);

	/*
	 * sel=5 spatial selection is separate from both bichromatic TSETSE
	 * inversions.  ppat/pdur/ppwr and stof are the original spatial 180
	 * controls; Ge supplies the slice-selection gradient.
	 */

		delay(20.0e-6);
		obsoffset(tof1);
		zgradpulse(gzlvl2,gt1);
		delay(gstab0);
		obspower(pwr_sel);
		obspwrf(4095.0);
		rgradient('z',Ge);
		if(sel==4)
		shaped_pulse(shp_sel,pw_sel,v7,rof1,rof1);
		if(sel==5)
		shaped_pulse(shp_sel,pw_sel,v12,rof1,rof1);
		rgradient('z',0.0);
		delay(gstab0);
		zgradpulse(gzlvl2,gt1);
		delay(gstab);
		obsoffset(tof);
		obspower(tpwr);
		obspwrf(4095.0);
	}
/*
      delay(retdly);
	//pi chirp RF
      obsoffset(stof);
      obspower(ppwr);
      obspwrf(4095);      rgradient('z',Ge);
      shaped_pulse(ppat,pdur,zero,rof1,rof2);
      rgradient('z',0);
      delay(retdly);
 
       //pi chirp RF
      obsoffset(stof);
      obspower(ppwr);
      obspwrf(4095);
      rgradient('z',-Ge+GE);
      shaped_pulse(ppat,pdur,zero,rof1,rof2);
      rgradient('z',0);
      delay(retdly);

      delay(mix);
*/
if(CS==1)
{
obspower(tpwr);
obspwrf(4095);
 rgpulse(pw,t1,rof1,rof2);
delay(retdly);}

	if(cosy==1)
	{
		delay(mixT);
		obspower(tpwr);
		zgradpulse(gzlvl3,gt1);
		delay(20e-6);
		//if(sel==4)
			rgpulse(pw,v2,rof1,rof2);
		//else
			//rgpulse(pw,v5,rof1,rof2);
		//rgradient('z',0);
		delay(20e-6);
		zgradpulse(gzlvl3,gt1);
	}
	
	if(TOCSY==1)
   {
	obspower(tpwr);//
	obsoffset(tof);
	if((sel==4) || (sel==5))
		rgpulse(pw,v10,rof1,rof2);
	else
		rgpulse(pw,zero,rof1,rof2);
	delay(d2);
/*
	rgradient('z',gzlvl3);	
	delay(gt1);
	rgradient('z',0);
*/
	delay(tau2);

	obspower(p3pwr);

	if((sel==4) || (sel==5))
		SpinLock("mlev17",tau3,pp,v10);
	else
		SpinLock("mlev17",tau3,pp,zero);

	delay(tau2);
/*
	rgradient('z',gzlvl3);
	delay(gt1);
	rgradient('z',0);
*/
	obspower(tpwr);
	if((sel==4) || (sel==5))
		rgpulse(pw,v10,rof1,rof2);
	else
		rgpulse(pw,v2,rof1,rof2);

}
 

   /* --- observe period --- */
   status(C);
	if(EPSI==0)
	{
	startacq(getval("alfa"));
	sample(getval("at"));
	recoff();	
	endacq();	
	}
	if(EPSI==1)
	{
/*
		delay(20e-6);
		obsoffset(tof1);
		zgradpulse(gzlvl2,gt1);
		obspower(pwr_sel);
		delay(20e-6);
		rgradient('z',Ge);
		shaped_pulse(shp_sel,pw_sel,zero,rof1,rof1);
		rgradient('z',0);
		delay(20e-6);
		zgradpulse(gzlvl2,gt1);
*/

/*   decoding period of spatial-encoding 20130320    */
	// purge gradient
	//delay(retdly);
	delay(gstab);
	gradient('z',ppg);
	delay(purge);
	rgradient('z',0);

	//delay(retdly);
	//gradient('x',ppgx);
	//delay(purgex);
	//rgradient('x',0);

	//delay(retdly);	  
	delay(gstab);
	// acquisition period 
	obsoffset(tof);
        obspower(tpwr);
        obspwrf(4095);
	for (i=1;i<=np2;i++)
	   {
		rcvron();
		rgradient('z',Ga);
                acquire(np1,1/sw); 
		rgradient('z',0.0);		rcvroff(); 
		delay(0.5*retdly);
		//rgpulse(2*pw,0,rof1,rof2);
		delay(0.5*retdly);

		rcvron();
		rgradient('z',-Ga+GA);
		acquire(np1,1/sw); 
		rgradient('z',0.0);
		rcvroff();  
		delay(0.5*retdly);
		//rgpulse(2*pw,0,rof1,rof2);
		delay(0.5*retdly);

		rcvron();
		rgradient('z',Ga);
                acquire(np1,1/sw); 
		rgradient('z',0.0);		rcvroff(); 
		delay(0.5*retdly);
		//rgpulse(2*pw,two,rof1,rof2);
		delay(0.5*retdly);

		rcvron();
		rgradient('z',-Ga+GA);
		acquire(np1,1/sw); 
		rgradient('z',0.0);
		rcvroff();  
		delay(0.5*retdly);
		//rgpulse(2*pw,two,rof1,rof2);
		delay(0.5*retdly);
	      }
	}

  printf("Ge:%.0f\t\t",Ge);
  printf("GE:%.0f\t\t",GE);
  printf("Ga:%.0f\t\t",Ga);
  printf("GA:%.0f\n",GA);

  printf("pdur:%.3f\t\t",pdur);
  printf("ppwr:%.0f\n",ppwr);

  printf("ppg:%.0f\t",ppg);
  printf("purge:%.6f\t",purge);
  printf("ppgx:%.0f\t",ppgx);
  printf("purgex:%.6f\t",purgex);
  printf("pathsel:%.0f\n",pathsel);

  printf("np1:%.0f\t\t",np1);
  printf("np2:%.0f\n",np2);

  printf("mix:%.5f\t\t",mix);
  printf("mix1:%.5f\n",mix1);

  printf("stof:%.0f\t\t",stof);
  printf("f1tof:%.0f\t\t",f1tof);
  printf("f2tof:%.0f\n",f2tof);

  printf("acqdel:%f\t\t",acqdel);
  printf("retdly:%.6f\n",retdly);

  printf("ppat:%s\n",ppat);
}
