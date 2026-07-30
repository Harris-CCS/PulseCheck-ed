package com.optum.pulsecheck.model.collections;

import com.optum.pulsecheck.model.VitalRange;

import javax.xml.bind.annotation.XmlRootElement;
import java.util.List;

/**
 * Created by zsyed1 on 3/24/15.
 */

@XmlRootElement
public class VitalRangeCollection {

    private List<VitalRange> vitalRanges;

    public VitalRangeCollection() {

    }

    public List<VitalRange> getVitalRanges() {
        return vitalRanges;
    }

    public void setVitalRanges(List<VitalRange> vitalRanges) {
        this.vitalRanges = vitalRanges;
    }
}
