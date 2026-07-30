/* JavaScript library for toolbar-esque manipulation of select boxes.
   (Move options up, down, and from one select box to another.) */

/* Move an option up one position
   Parameters:
      obj_id: The ID attribute of the select box object
              containing the option that should be moved up.
*/
function moveUp(obj_id) {
   sel_obj = document.getElementById(obj_id);
   if (sel_obj) {
      cur_pos = sel_obj.options.selectedIndex;
      if (cur_pos > 0) {
         swap_options(sel_obj, cur_pos, cur_pos-1);
      }
   }
}


/* Move an option down one position
   Parameters:
      obj_id: The ID attribute of the select box object
              containing the option that should be moved down.
*/
function moveDown(obj_id) {
   sel_obj = document.getElementById(obj_id);
   if (sel_obj) {
      cur_pos = sel_obj.options.selectedIndex;
      if (cur_pos < sel_obj.options.length-1) {
         swap_options(sel_obj, cur_pos, cur_pos+1);
      }
   }
}


/* Swap the positions of two options
   Parameters:
      sel_obj: The select object that contains the options to swap
      pos1:    The position of the selected option within the
               options array
      pos2:    The position of the option that the selected option
               will swap with
*/
function swap_options(sel_obj, pos1, pos2) {
   temp = sel_obj.options[pos2];
   temp2 = sel_obj.options[pos1];
   sel_obj.options[pos1] = new Option(temp.text,temp.value);
   sel_obj.options[pos2] = new Option(temp2.text,temp2.value);
   sel_obj.options[pos2].selected = true;
}


/* Move an option from one select box to another
   Parameters:
      source_id: The ID attribute of the select box object
                 containing the option to move.
      dest_id:   The ID attribute of the select box object
                 where the option from source_id should be moved.
*/
function addOpt(source_id,dest_id) {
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
               insertOptionAt(dest_obj,cur_opt,dest_obj.options.selectedIndex);
               dest_obj.options.selectedIndex = pos;
               dest_obj.options[pos].selected = true;
            // Otherwise just put it at the bottom
            } else {
               dest_obj.options[dest_obj.options.length]=new Option(cur_opt.text, cur_opt.value);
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


/* Insert an option at a desired location.  This doesn't work the
   easy way in IE.  Instead of being able to manipulate the options
   array directly, you need to pull the options out into an array,
   manipulate that array, and then recreate the options array from
   the resulting array.  Luckily it's pretty quick, even with a lot
   of options being moved around.
   Parameters:
      sel_obj: The select object where the option will be inserted.
      opt:     The option object being inserted.
      idx:     The position within the select object where the option
               will be inserted (0-options.length).
*/
function insertOptionAt(sel_obj, opt, idx) {
   opts = new Array();
   len = sel_obj.options.length;

   // Pull all options out of the select element and into the array
   for(i=0; i<len; i++) { opts[i] = sel_obj.options[i]; }

   // Move each of the options at & following the insert position down a spot
   for (i=len; i>idx; i--) { opts[i] = opts[i-1]; }

   opts[idx] = opt;           // Put the new option in its place

   // Put the manipulated order options back into the select element
   for(i=0; i<opts.length; i++) {
      sel_obj.options[i] = new Option(opts[i].text, opts[i].value);
   }
}


/* Read the options from a select object and put their values into
   a destination text/hidden field, comma-delimited, in the order
   that they appear in the select box.
   Parameters:
      originId:  The select box object that option values should be read from
      destFldId: The ID of the text/hidden field where the list of option
                 values should be stored.

*/
function updateOpts(originId, destFldId, delimiter) {
  if (typeof delimiter == "undefined") {
    delimiter = ','; 
  }  
  var values = jQuery.map(jQuery('#' + originId + ' option'), function(opt) {
    return opt.value;  
  });
  
  jQuery('#' + destFldId).val(values.join(delimiter));
}