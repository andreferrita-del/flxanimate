
package flxanimate.data;

#if macro
import haxe.macro.Expr;
#end

class MacroAnimationData
{
	public static macro function getFieldBool(
		abstracto:ExprOf<Dynamic>,
		things:Array<String>
	):ExprOf<Dynamic>
	{
		#if macro
		if (things == null || things.length == 0)
			return macro null;

		var field = things.shift();

		var nullCoalesce:Expr = macro obj.$field;

		for (thing in things)
		{
			nullCoalesce = macro ($nullCoalesce != null ? $nullCoalesce : obj.$thing);
		}

		return macro
		{
			var obj:Dynamic = $abstracto;

			var res:Dynamic = obj != null
				? $nullCoalesce
				: null;

			res;
		};
		#else
		return macro null;
		#end
	}
}
