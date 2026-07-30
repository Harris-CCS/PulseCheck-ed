// Javascript library for custom indicators (mostly form validation)

// Limit selections to 20 indicators
function validateAdd() {
	var sel_obj = document.getElementById('select_indicators');
	var sel_avail_obj = document.getElementById('select_avail_indicators');
	var selected_count = 0;
	for (cur_pos = 0; cur_pos < sel_avail_obj.options.length; cur_pos++) {
		if (sel_avail_obj.options[cur_pos].selected == true) {
			selected_count++;
		}
	}
	if (sel_obj.length + selected_count > 20) {
		alert('You can only have 20 current indicators.');
		return false;
	}
	ci_addOpt('select_avail_indicators','select_indicators');
	updateOpts('select_indicators','select_indicator_vals');
	return true;
}

// Fairly ugly (but effective) hack to make sure all items in the select box get send in the POST data
function submit_indicators() {
	var sel_obj = document.getElementById('select_indicators');
	for (var i = 0; i < sel_obj.options.length; i++) {
		sel_obj.options[i].selected = true;
	}
	return true;
}

// Update the possible choices on the left when site dropdown has changed
function change_site() {
	var sel_site = document.getElementById('select_site');
	var site = sel_site.options[sel_site.selectedIndex].value;
	var sel_avail_obj = document.getElementById('select_avail_indicators');
	// Clear out the list of available indicators
	while (sel_avail_obj.hasChildNodes()) {
		sel_avail_obj.removeChild(sel_avail_obj.options[0]);
	}
	// Populate the list of available indicators according to proper settings
	var active = 'active'; // only active by default
	var statuses = document.getElementsByName('status');
	var ct = statuses.length;
	for (var i = 0; i < ct; i++) {
		if (statuses[i].checked == true) {
			active = statuses[i].value; // inactive, or all
		}
	}
	var selected_obj = document.getElementById('select_indicators');
	var hid_obj = document.getElementById('hidden_indicators');
	loop1:
	for (var i = 0; i < hid_obj.options.length; i++) {
		var hid_opt = hid_obj.options[i];
		// use HTML5's classList property
		if (site == 'all' || hid_opt.classList.contains('site' + site)) {
			// this option is for the selected site, but does it meet the active/inactive/all criteria?
			if (active == 'all'
				|| (active == 'active'   && hid_opt.classList.contains('active')   )
				|| (active == 'inactive' && hid_opt.classList.contains('inactive') )
			) {
				// this option (hid_obj) is the right site and status, but we don't want to
				// show it again if it is already in the right-hand box
				for (var j = 0; j < selected_obj.options.length; j++) {
					var s_opt = selected_obj.options[j];
					if (s_opt.value == hid_opt.value) {
						continue loop1; // skip this one
					}
				}
				var clone = hid_opt.cloneNode(true);
				sel_avail_obj.appendChild(clone);
			}
		}
	}
}

// Duplicate the functionality of client04.js, but preserving classes
function ci_addOpt(source_id, dest_id) {
   src_obj = document.getElementById(source_id);
   dest_obj = document.getElementById(dest_id);
   if (src_obj && dest_obj && src_obj.options.selectedIndex >= 0) {
      /* Used to keep track of items to be removed from source.
         Can't remove them while adding them to the destination,
         because that throws off the loop and positioning
      */
      remove_ary = new Array();
      for(cur_pos=0; cur_pos<src_obj.options.length; cur_pos++) {
         if (src_obj.options[cur_pos].selected) {
            cur_opt = src_obj.options[cur_pos];
            remove_ary[remove_ary.length] = cur_pos;
            /* If the destination select box has an option selected,
               insert the new option above the currently selected option.
               (This is the way standard toolbar config works.) */
            if (dest_obj.options.selectedIndex >= 0) {
               pos = dest_obj.options.selectedIndex+1;
               ci_insertOptionAt(dest_obj,cur_opt,dest_obj.options.selectedIndex);
               dest_obj.options.selectedIndex = pos;
               dest_obj.options[pos].selected = true;
            // Otherwise just put it at the bottom
            } else {
               dest_obj.options[dest_obj.options.length] = cur_opt.cloneNode(true);
            }
         }
      }
      // Have to go through array in reverse order to keep positioning correct
      remove_ary = remove_ary.reverse();
      for(i=0; i<remove_ary.length; i++) {
        src_obj.remove(remove_ary[i]);
      }
   }
}

function ci_insertOptionAt(sel_obj, opt, idx) {
   opts = new Array();
   len = sel_obj.options.length;
   // Pull all options out of the select element and into the array
   for(i=0; i<len; i++) { opts[i] = sel_obj.options[i]; }
   // Move each of the options at & following the insert position down a spot
   for (i=len; i>idx; i--) { opts[i] = opts[i-1]; }
   opts[idx] = opt;           // Put the new option in its place
   // Put the manipulated order options back into the select element
   for(i=0; i<opts.length; i++) {
      sel_obj.options[i] = opts[i].cloneNode(true);
   }
}

function ci_moveUp(obj_id) {
   sel_obj = document.getElementById(obj_id);
   if (sel_obj) {
      cur_pos = sel_obj.options.selectedIndex;
      if (cur_pos > 0) {
         ci_swap_options(sel_obj, cur_pos, cur_pos-1);
      }
   }
}

function ci_moveDown(obj_id) {
   sel_obj = document.getElementById(obj_id);
   if (sel_obj) {
      cur_pos = sel_obj.options.selectedIndex;
      if (cur_pos < sel_obj.options.length-1) {
         ci_swap_options(sel_obj, cur_pos, cur_pos+1);
      }
   }
}

function ci_swap_options(sel_obj, pos1, pos2) {
   temp = sel_obj.options[pos2];
   temp2 = sel_obj.options[pos1];
   sel_obj.options[pos1] = temp.cloneNode(true);
   sel_obj.options[pos2] = temp2.cloneNode(true);
   sel_obj.options[pos2].selected = true;
}

function toggleBackground(parentNode) {
  var classes = new String(parentNode.classList);
  if (classes.indexOf("ui-red-background") > 0 ) {
    parentNode.className = classes.replace("ui-red-background","");
  } else {
    parentNode.className += " ui-red-background";
  }
}

function setTitle(obj) {
  if ( obj.checked) {
    obj.setAttribute('title','Active');
  } else {
    obj.setAttribute('title','Inactive');
  }
}

function openImaginator(parent) {
  var url = "ibex7v.ibx";
  var code = parent.getElementsByClassName('input-subcode')[0];
  var pid = window.document.getElementsByClassName('input-parent')[0];
  pid.setAttribute('value',parent.id);
  var params = new Array('popup=1','id={{model.id}}','code='+code.getAttribute('value'));
  var query = params.join('&');
  var imaginator = window.open(url + "?" + query,"Image Selector","toolbar=0,location=0,status=0,menubar=0,scrollbars=yes,resizable=yes,height=320,width=660,alwaysRaised=yes");
}

function removeImage(parent) {
  parent.querySelector('img').setAttribute('src','');
  parent.querySelector('#removeimage').setAttribute('class','ui-icon-remove ui-icon-hidden');
  var code = parent.querySelector('.input-subcode').getAttribute('value');
  window.document.getElementById('subcode').setAttribute('value',code);
  window.document.getElementById('selectedname').setAttribute('value','');
  var pid = window.document.getElementsByClassName('input-parent')[0];
  pid.setAttribute('value',parent.id);
  parent.querySelector('#filenum').setAttribute('value', '');
}
