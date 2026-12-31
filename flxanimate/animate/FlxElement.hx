
package flxanimate.animate;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.math.FlxMath;
import flixel.util.FlxDestroyUtil.IFlxDestroyable;
import flixel.FlxObject;
import flxanimate.geom.FlxMatrix3D;
import flixel.math.FlxPoint;
import flxanimate.data.AnimationData;
import flixel.math.FlxMatrix;
import openfl.geom.ColorTransform;
import flixel.graphics.frames.FlxFrame;

@:access(flxanimate.animate.SymbolParameters)
class FlxElement extends FlxObject implements IFlxDestroyable
{
	@:allow(flxanimate.animate.FlxKeyFrame)
	var _parent:FlxKeyFrame;

	/**
	 * All the other parameters that are exclusive to the symbol.
	 * @see verify
	 */
	public var symbol(default, null):SymbolParameters = null;

	/**
	 * The name of the bitmap itself.
	 */
	public var bitmap(default, set):String;

	/**
	 * The matrix that the symbol or bitmap has.
	 */
	public var matrix(default, set):FlxMatrix;

	@:allow(flxanimate.FlxAnimate)
	var _matrix:FlxMatrix = new FlxMatrix();

	var _refMat:FlxMatrix = null;

	@:allow(flxanimate.FlxAnimate)
	var _color:ColorTransform = new ColorTransform();

	@:allow(flxanimate.FlxAnimate)
	var _scrollF:FlxPoint;

	public var scaleX(default, set):Float = 1;
	public var scaleY(default, set):Float = 1;

	public var rotation:Float = 0;

	public function new(
		?bitmap:String = null,
		?symbol:SymbolParameters = null,
		?matrix:FlxMatrix = null
	)
	{
		super();

		this.bitmap = bitmap;
		this.symbol = symbol;

		if (symbol != null)
			symbol._parent = this;

		this.matrix = matrix == null ? new FlxMatrix() : matrix;
	}

	override public function toString()
	{
		return '{matrix: $matrix, bitmap: $bitmap}';
	}

	override public function destroy()
	{
		super.destroy();

		_parent = null;

		if (symbol != null)
		{
			symbol.destroy();
			symbol = null;
		}

		bitmap = null;
		matrix = null;
	}

	public function updateRender(
		elapsed:Float,
		curFrame:Int,
		dictionary:Map<String, FlxSymbol>,
		?swfRender:Bool = false
	)
	{
		update(elapsed);

		if (symbol != null && dictionary.exists(symbol.name))
		{
			var length = dictionary[symbol.name].length;

			if (length <= 0)
				return;

			var curFF = curFrame + symbol.firstFrame;

			curFF = switch (symbol.loop)
			{
				case Loop:
					curFF % length;

				case PlayOnce:
					cast FlxMath.bound(curFF, 0, length - 1);

				default:
					symbol.firstFrame;
			};

			symbol.update(curFF);

			@:privateAccess
			if (symbol._renderDirty && _parent != null && _parent._cacheAsBitmap)
			{
				symbol._renderDirty = false;
				_parent._renderDirty = true;
			}

			dictionary[symbol.name].updateRender(
				elapsed,
				curFF,
				dictionary,
				swfRender
			);
		}
	}

	static var matrixNames = [
		"m00",
		"m01",
		"m10",
		"m11",
		"m30",
		"m31"
	];

	/**
	 * Reads a matrix from JSON data.
	 */
	static function readMatrix(data:Dynamic):Array<Float>
	{
		var result:Array<Float> = [1, 0, 0, 1, 0, 0];

		if (data == null)
			return result;

		if (Std.isOfType(data, Array))
		{
			var values:Array<Dynamic> = cast data;

			if (values.length >= 16)
			{
				result[0] = values[0];
				result[1] = values[1];
				result[2] = values[4];
				result[3] = values[5];
				result[4] = values[12];
				result[5] = values[13];
			}
			else if (values.length >= 6)
			{
				for (i in 0...6)
				{
					if (values[i] != null)
						result[i] = values[i];
				}
			}

			return result;
		}

		for (i in 0...matrixNames.length)
		{
			var value:Dynamic = Reflect.field(data, matrixNames[i]);

			if (value != null)
				result[i] = value;
		}

		return result;
	}

	/**
	 * Reads the first frame.
	 */
	static function readFirstFrame(value:Dynamic):Int
	{
		if (value == null)
			return 0;

		return Std.int(value);
	}

	/**
	 * Creates an element from the standard JSON format.
	 */
	public static function fromJSON(element:Element)
	{
		var isSymbol = element.SI != null;

		var params:SymbolParameters = null;

		if (isSymbol)
		{
			params = new SymbolParameters();

			params.instance = element.SI.IN;

			params.type = switch (element.SI.ST)
			{
				case movieclip, "movieclip":
					MovieClip;

				case button, "button":
					Button;

				default:
					Graphic;
			};

			var instanceBlend = params.instance.indexOf("_bl");

			if (instanceBlend != -1)
			{
				instanceBlend += 3;

				var end = params.instance.indexOf("_", instanceBlend);

				if (end != -1)
				{
					params.blendMode = cast Std.parseInt(
						params.instance.substring(instanceBlend, end)
					);

					params.instance = params.instance.substring(end + 1);
				}
			}

			var lp:LoopType;

			if (element.SI.LP == null)
				lp = loop;
			else
				lp = cast element.SI.LP.split("R")[0];

			params.loop = switch (lp)
			{
				case playonce, "playonce":
					PlayOnce;

				case singleframe, "singleframe":
					SingleFrame;

				default:
					Loop;
			};

			params.reverse = element.SI.LP != null
				&& StringTools.contains(element.SI.LP, "R");

			params.firstFrame = readFirstFrame(element.SI.FF);

			params.colorEffect = AnimationData.fromColorJson(element.SI.C);

			params.name = element.SI.SN;

			var transformPoint:Dynamic = element.SI.TRP;

			if (transformPoint != null)
			{
				var tx:Dynamic = Reflect.field(transformPoint, "x");
				var ty:Dynamic = Reflect.field(transformPoint, "y");

				params.transformationPoint = FlxPoint.weak(
					tx == null ? 0.0 : (cast tx : Float),
					ty == null ? 0.0 : (cast ty : Float)
				);
			}
			else
			{
				params.transformationPoint = FlxPoint.weak(0, 0);
			}

			params.filters = AnimationData.fromFilterJson(element.SI.F);
		}

		var matrixData:Dynamic;

		if (isSymbol)
			matrixData = element.SI.M3D;
		else
			matrixData = element.ASI.M3D;

		var m = readMatrix(matrixData);

		var pos:Dynamic;

		if (isSymbol)
			pos = element.SI.bitmap.POS;
		else
			pos = element.ASI.POS;

		var posX:Float = 0;
		var posY:Float = 0;

		if (pos != null)
		{
			var px:Dynamic = Reflect.field(pos, "x");
			var py:Dynamic = Reflect.field(pos, "y");

			if (px != null)
				posX = cast px;

			if (py != null)
				posY = cast py;
		}

		var bitmapName:String;

		if (isSymbol)
			bitmapName = element.SI.bitmap.N;
		else
			bitmapName = element.ASI.N;

		var resultMatrix = new FlxMatrix(
			m[0],
			m[1],
			m[2],
			m[3],
			m[4] + posX,
			m[5] + posY
		);

		return new FlxElement(bitmapName, params, resultMatrix);
	}

	/**
	 * Creates an element from the extended JSON format.
	 */
	public static function fromJSONEx(element:Element)
	{
		var isSymbol = element.SI != null;

		var params:SymbolParameters = null;

		if (isSymbol)
		{
			params = new SymbolParameters();

			params.instance = element.SI.IN;

			params.type = switch (element.SI.ST)
			{
				case movieclip, "movieclip":
					MovieClip;

				case button, "button":
					Button;

				default:
					Graphic;
			};

			params.blendMode = element.SI.B;

			var lp:LoopType;

			if (element.SI.LP == null)
				lp = loop;
			else
				lp = cast element.SI.LP.split("R")[0];

			params.loop = switch (lp)
			{
				case playonce, "playonce":
					PlayOnce;

				case singleframe, "singleframe":
					SingleFrame;

				default:
					Loop;
			};

			params.reverse = element.SI.LP != null
				&& StringTools.contains(element.SI.LP, "R");

			params.firstFrame = readFirstFrame(element.SI.FF);

			params.colorEffect = AnimationData.fromColorJson(element.SI.C);

			params.name = element.SI.SN;

			var transformPoint:Dynamic = element.SI.TRP;

			if (transformPoint != null)
			{
				var tx:Dynamic = Reflect.field(transformPoint, "x");
				var ty:Dynamic = Reflect.field(transformPoint, "y");

				params.transformationPoint = FlxPoint.weak(
					tx == null ? 0.0 : (cast tx : Float),
					ty == null ? 0.0 : (cast ty : Float)
				);
			}
			else
			{
				params.transformationPoint = FlxPoint.weak(0, 0);
			}

			params.filters = AnimationData.fromFilterJsonEx(element.SI.F);
		}

		var matrixData:Dynamic;

		if (isSymbol)
		{
			if (element.SI.MX != null)
				matrixData = element.SI.MX;
			else
				matrixData = element.SI.M3D;
		}
		else
		{
			if (element.ASI.MX != null)
				matrixData = element.ASI.MX;
			else
				matrixData = element.ASI.M3D;
		}

		var m = readMatrix(matrixData);

		var bitmapName:String;

		if (isSymbol)
			bitmapName = element.SI.bitmap.N;
		else
			bitmapName = element.ASI.N;

		var resultMatrix = new FlxMatrix(
			m[0],
			m[1],
			m[2],
			m[3],
			m[4],
			m[5]
		);

		return new FlxElement(bitmapName, params, resultMatrix);
	}

	function set_bitmap(value:String)
	{
		if (value != bitmap && symbol != null && symbol.cacheAsBitmap)
			symbol._renderDirty = true;

		return bitmap = value;
	}

	function set_matrix(value:FlxMatrix)
	{
		if (value == null)
			value = new FlxMatrix();

		matrix = value;

		return value;
	}

	function set_scaleX(value:Float)
	{
		if (scaleX == value)
			return value;

		if (matrix != null)
			matrix.a = value;

		if (_refMat != null)
			_refMat.a = value;

		return scaleX = value;
	}

	function set_scaleY(value:Float)
	{
		if (scaleY == value)
			return value;

		if (matrix != null)
			matrix.d = value;

		if (_refMat != null)
			_refMat.d = value;

		return scaleY = value;
	}
}
