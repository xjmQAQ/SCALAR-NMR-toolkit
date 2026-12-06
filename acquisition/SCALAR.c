/* SCALAR pulse sequence for Varian/Agilent VnmrJ.
 * sel = 1: direct slice selection; sel = 2: preselection and slice selection.
 * TOCSY = 0: direct EPSI; TOCSY = 1: MLEV-17 mixing before EPSI.
 */

#include <standard.h>
#include <chempack.h>

/* Four-step phase tables in units of 90 degrees. */
static int ph_select[4] = {0, 1, 1, 0};
static int ph_recall[4] = {0, 0, 2, 2};
static int ph_receiver_sel1[4] = {0, 2, 0, 2};
static int ph_sat[4] = {0, 2, 2, 0};

void pulsesequence(void)
{
    const double sel = getval("sel");
    const double tocsy = getval("TOCSY");
    const double Ge = getval("Ge");
    const double Ga = getval("Ga");
    const double GA = getval("GA");
    const double np1 = getval("np1");
    const double np2 = getval("np2");
    const double pw_sel = getval("pw_sel");
    const double pwr_sel = getval("pwr_sel");
    const double gzlvl2 = getval("gzlvl2");
    const double gt1 = getval("gt1");
    const double ppg = getval("ppg");
    const double purge = getval("purge");
    const double gstab = getval("gstab");
    const double retdly = getval("retdly");
    const double switch_delay = 20.0e-6;
    char shp_sel[MAXSTR];
    int cycle;
    int lobe;

    if (sel != 1.0 && sel != 2.0) {
        abort_message("SCALAR: sel must be 1 or 2");
        return;
    }
    if (tocsy != 0.0 && tocsy != 1.0) {
        abort_message("SCALAR: TOCSY must be 0 or 1");
        return;
    }
    getstr("shp_sel", shp_sel);

    settable(t1, 4, ph_select);
    getelem(t1, ct, v1);
    if (tocsy == 1.0) {
        settable(t2, 4, ph_recall);
        getelem(t2, ct, v2);
    }
    if (satmode[0] == 'y') {
        settable(t4, 4, ph_sat);
        getelem(t4, ct, v4);
    }
    if (sel == 1.0) {
        settable(t3, 4, ph_receiver_sel1);
        getelem(t3, ct, oph);
    } else {
        /* sel = 2: 0220 for direct EPSI, or 0202 after TOCSY recall. */
        dbl(v1, oph);
        if (tocsy == 1.0)
            add(oph, v2, oph);
        mod4(oph, oph);
    }

    status(A);
    if (satmode[0] == 'y') {
        if (d1 - satdly > 0.02)
            delay(d1 - satdly);
        else
            delay(0.02);
        satpulse(satdly, v4, rof1, rof1);
    } else {
        delay(d1);
    }

    status(B);
    obsoffset(tof);
    obspower(tpwr);
    rgpulse(pw, zero, rof1, rof2);

    if (sel == 1.0) {
        delay(switch_delay);
        obsoffset(tof);
    } else {
        const double tof1 = getval("tof1");

        /* The archived console uses the waveform identifier "3mol". */
        zgradpulse(gzlvl2 + 2600.0, gt1);
        delay(switch_delay);
        obsoffset(tof);
        obspower(12.0);
        shaped_pulse("3mol", 0.0617, v1, rof1, rof1);
        delay(switch_delay);
        zgradpulse(gzlvl2 + 2600.0, gt1);
        delay(switch_delay);
        obsoffset(tof1);
    }

    zgradpulse(gzlvl2, gt1);
    obspower(pwr_sel);
    delay(switch_delay);
    rgradient('z', Ge);
    if (sel == 1.0)
        shaped_pulse(shp_sel, pw_sel, v1, rof1, rof1);
    else
        shaped_pulse(shp_sel, pw_sel, zero, rof1, rof1);
    rgradient('z', 0.0);
    delay(switch_delay);
    zgradpulse(gzlvl2, gt1);

    if (tocsy == 1.0) {
        const double tau2 = getval("tau2");
        const double tau3 = getval("tau3");
        const double pp = getval("pp");
        const double p3pwr = getval("p3pwr");

        obspower(tpwr);
        obsoffset(tof);
        rgpulse(pw, zero, rof1, rof2);
        delay(d2);
        delay(tau2);
        obspower(p3pwr);
        SpinLock("mlev17", tau3, pp, zero);
        delay(tau2);
        obspower(tpwr);
        rgpulse(pw, v2, rof1, rof2);
    }

    status(C);
    delay(gstab);
    gradient('z', ppg);
    delay(purge);
    rgradient('z', 0.0);
    delay(gstab);

    obsoffset(tof);
    obspower(tpwr);
    obspwrf(4095.0);
    for (cycle = 1; cycle <= np2; ++cycle) {
        for (lobe = 0; lobe < 4; ++lobe) {
            rcvron();
            rgradient('z', lobe % 2 == 0 ? Ga : -Ga + GA);
            acquire(np1, 1.0 / sw);
            rgradient('z', 0.0);
            rcvroff();
            delay(0.5 * retdly);
            delay(0.5 * retdly);
        }
    }
}
